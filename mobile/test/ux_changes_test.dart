import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uphaar/main.dart';
import 'package:uphaar/providers/auth_provider.dart';
import 'package:uphaar/providers/theme_provider.dart';
import 'package:uphaar/screens/create_screen.dart';
import 'package:uphaar/screens/login_screen.dart';
import 'package:uphaar/screens/profile_screen.dart';
import 'package:uphaar/services/api_service.dart';
import 'package:uphaar/theme/uphaar_theme.dart';

class _Tokens extends TokenStore {
  _Tokens({this.access, this.cached});
  String? access;

  /// The saved profile, which the app keeps in secure storage next to the tokens.
  String? cached;
  bool cleared = false;

  @override
  Future<String?> readCachedUser() async => cached;
  @override
  Future<void> saveCachedUser(String json) async => cached = json;
  @override
  Future<void> clearCachedUser() async => cached = null;

  @override
  Future<String?> readAccess() async => access;
  @override
  Future<String?> readRefresh() async => access == null ? null : 'refresh';
  @override
  Future<void> clear() async {
    cleared = true;
    access = null;
  }

  @override
  Future<void> save(String a, String r) async => access = a;
}

double _contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final l1 = lum(a), l2 = lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Widget _host(
  ApiService api,
  AuthProvider auth,
  Widget home, {
  Brightness brightness = Brightness.light,
}) {
  final theme = ThemeProvider();
  return MultiProvider(
    providers: [
      Provider.value(value: api),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: theme),
    ],
    child: MaterialApp(
      theme: buildUphaarTheme(
        theme.preset,
        TargetPlatform.android,
        brightness: brightness,
      ),
      home: home,
    ),
  );
}

final _asha = jsonEncode({'displayName': 'Asha', 'handle': 'asha'});

void main() {
  group('boot', () {
    test(
      'opens instantly from the saved profile without waiting on the network',
      () async {
        SharedPreferences.setMockInitialValues({});
        final api = ApiService(_Tokens(access: 'a', cached: _asha));
        final never = Completer<void>();
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) async {
              await never.future; // the server never answers
            },
          ),
        );
        final auth = AuthProvider(api);

        await auth.boot().timeout(const Duration(seconds: 1));

        expect(auth.ready, isTrue);
        expect(auth.signedIn, isTrue);
        expect(auth.user?['handle'], 'asha');
      },
    );

    test(
      'with no saved session it is ready immediately and signed out',
      () async {
        SharedPreferences.setMockInitialValues({});
        final auth = AuthProvider(ApiService(_Tokens()));
        await auth.boot().timeout(const Duration(seconds: 1));
        expect(auth.ready, isTrue);
        expect(auth.signedIn, isFalse);
      },
    );

    test(
      'a rejected session is cleared after the background refresh',
      () async {
        SharedPreferences.setMockInitialValues({});
        final tokens = _Tokens(access: 'stale', cached: _asha);
        final api = ApiService(tokens);
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) => h.reject(
              DioException(
                requestOptions: o,
                response: Response(requestOptions: o, statusCode: 401),
                type: DioExceptionType.badResponse,
              ),
            ),
          ),
        );
        final auth = AuthProvider(api);
        await auth.boot();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(tokens.cleared, isTrue);
        expect(auth.signedIn, isFalse);
      },
    );

    test('being offline keeps the saved person signed in', () async {
      SharedPreferences.setMockInitialValues({});
      final tokens = _Tokens(access: 'a', cached: _asha);
      final api = ApiService(tokens);
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) => h.reject(
            DioException(
              requestOptions: o,
              type: DioExceptionType.connectionError,
            ),
          ),
        ),
      );
      final auth = AuthProvider(api);
      await auth.boot();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(tokens.cleared, isFalse);
      expect(auth.signedIn, isTrue);
    });

    test('logout signs out at once and forgets the saved profile', () async {
      SharedPreferences.setMockInitialValues({});
      final tokens = _Tokens(access: 'a', cached: _asha);
      final api = ApiService(tokens);
      final hit = Completer<void>();
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) async {
            await hit.future; // revoke call is slow
          },
        ),
      );
      final auth = AuthProvider(api)..user = {'displayName': 'Asha'};

      await auth.logout().timeout(const Duration(seconds: 1));

      expect(auth.signedIn, isFalse);
      expect(tokens.cleared, isTrue);
      expect(tokens.cached, isNull, reason: 'the saved profile is erased');
    });

    test(
      'a signed-in profile is saved to secure storage, not plain preferences',
      () async {
        SharedPreferences.setMockInitialValues({});
        final tokens = _Tokens(access: 'a');
        final api = ApiService(tokens);
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) => h.resolve(
              Response(
                requestOptions: o,
                data: {
                  'user': {
                    'displayName': 'Asha',
                    'handle': 'asha',
                    'email': 'asha@example.com',
                  },
                },
              ),
            ),
          ),
        );
        final auth = AuthProvider(api);
        await auth.boot();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(tokens.cached, contains('asha@example.com'));
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getKeys().where((k) => k.contains('cached_user')),
          isEmpty,
          reason: 'no email address in plain preferences',
        );
      },
    );
  });

  group('stored data', () {
    test(
      'an older copy of the profile in plain preferences is erased',
      () async {
        SharedPreferences.setMockInitialValues({
          'uphaar_cached_user': jsonEncode({'email': 'asha@example.com'}),
        });
        FlutterSecureStorage.setMockInitialValues({});
        final store = TokenStore();

        expect(
          await store.readCachedUser(),
          isNull,
          reason: 'the old copy is not trusted',
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey('uphaar_cached_user'), isFalse);
      },
    );

    test('the secure copy round-trips and clears', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final store = TokenStore();
      await store.saveCachedUser('{"handle":"asha"}');
      expect(await store.readCachedUser(), '{"handle":"asha"}');
      await store.clearCachedUser();
      expect(await store.readCachedUser(), isNull);
    });

    test('release builds refuse plain http and backups', () {
      final main = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(main, contains('android:allowBackup="false"'));
      expect(main, contains('android:usesCleartextTraffic="false"'));
      // Only debug builds may use http, to reach a server on this computer.
      final debug = File('android/app/src/debug/AndroidManifest.xml')
          .readAsStringSync();
      expect(debug, contains('android:usesCleartextTraffic="true"'));
      expect(main, isNot(contains('usesCleartextTraffic="true"')));
    });
  });

  group('theme', () {
    test('every brand has a readable light and dark palette', () {
      for (final preset in UphaarBrandPreset.values) {
        for (final b in Brightness.values) {
          final p = UphaarPalette.forPresetBrightness(preset, b);
          final tag = '${preset.name}/${b.name}';
          expect(
            _contrast(p.ink, p.scaffold),
            greaterThanOrEqualTo(7),
            reason: '$tag ink/scaffold',
          );
          expect(
            _contrast(p.ink, p.card),
            greaterThanOrEqualTo(7),
            reason: '$tag ink/card',
          );
          expect(
            _contrast(p.muted, p.card),
            greaterThanOrEqualTo(4.5),
            reason: '$tag muted/card',
          );
          expect(
            _contrast(p.onPrimary, p.primary),
            greaterThanOrEqualTo(4.5),
            reason: '$tag button label',
          );
          expect(
            _contrast(p.primary, p.card),
            greaterThanOrEqualTo(3),
            reason: '$tag accent on card',
          );
          expect(
            _contrast(p.onSage, p.sage),
            greaterThanOrEqualTo(4.5),
            reason: '$tag sage',
          );
          expect(
            _contrast(p.onDeep, p.deep),
            greaterThanOrEqualTo(4.5),
            reason: '$tag deep',
          );
        }
      }
    });

    test('dark theme is really dark and light stays light', () {
      for (final preset in UphaarBrandPreset.values) {
        final dark = buildUphaarTheme(
          preset,
          TargetPlatform.android,
          brightness: Brightness.dark,
        );
        final light = buildUphaarTheme(preset, TargetPlatform.android);
        expect(dark.brightness, Brightness.dark);
        expect(light.brightness, Brightness.light);
        expect(dark.scaffoldBackgroundColor.computeLuminance(), lessThan(0.1));
        expect(
          light.scaffoldBackgroundColor.computeLuminance(),
          greaterThan(0.5),
        );
        expect(
          dark.extension<UphaarPalette>()!.scaffold,
          dark.scaffoldBackgroundColor,
        );
      }
    });

    testWidgets('the app follows the phone setting', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens());
      final auth = AuthProvider(api)..ready = true;
      for (final mode in [Brightness.dark, Brightness.light]) {
        tester.platformDispatcher.platformBrightnessTestValue = mode;
        await tester.pumpWidget(UphaarApp(api: api, auth: auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final ctx = tester.element(find.byType(LoginScreen));
        expect(Theme.of(ctx).brightness, mode);
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });

    for (final b in Brightness.values) {
      testWidgets(
        'sign-in and create-list render in ${b.name} mode without overflow',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          final api = ApiService(_Tokens());
          final auth = AuthProvider(api)..ready = true;
          for (final screen in [const LoginScreen(), const CreateScreen()]) {
            await tester.pumpWidget(_host(api, auth, screen, brightness: b));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  });

  group('forms', () {
    testWidgets('sign-in fields have breathing room between them', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens());
      final auth = AuthProvider(api)..ready = true;
      await tester.pumpWidget(_host(api, auth, const LoginScreen()));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      final gap =
          tester.getTopLeft(fields.at(1)).dy -
          tester.getBottomLeft(fields.at(0)).dy;
      expect(gap, greaterThanOrEqualTo(14));
    });

    testWidgets('sign-up form spaces all three fields', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens());
      final auth = AuthProvider(api)..ready = true;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(api, auth, const LoginScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I need a new account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3));
      for (var i = 0; i < 2; i++) {
        final gap =
            tester.getTopLeft(fields.at(i + 1)).dy -
            tester.getBottomLeft(fields.at(i)).dy;
        expect(gap, greaterThanOrEqualTo(14), reason: 'gap after field $i');
      }
    });

    testWidgets('create-list fields are spaced apart', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens());
      final auth = AuthProvider(api)..ready = true;
      await tester.pumpWidget(_host(api, auth, const CreateScreen()));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      for (var i = 0; i < fields.evaluate().length - 1; i++) {
        final gap =
            tester.getTopLeft(fields.at(i + 1)).dy -
            tester.getBottomLeft(fields.at(i)).dy;
        expect(gap, greaterThanOrEqualTo(14), reason: 'gap after field $i');
      }
    });
  });

  group('profile', () {
    Future<(AuthProvider, ApiService)> open(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens(access: 'a'));
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            h.resolve(
              Response(
                requestOptions: o,
                data: {
                  'user': {'displayName': 'Asha Rao', 'handle': 'asha'},
                  'wishes': <Object>[],
                },
              ),
            );
          },
        ),
      );
      final auth = AuthProvider(api)
        ..ready = true
        ..user = {
          'displayName': 'Asha Rao',
          'handle': 'asha',
          'email': 'a@b.co',
        };
      await tester.pumpWidget(_host(api, auth, const ProfileScreen()));
      await tester.pumpAndSettle();
      return (auth, api);
    }

    testWidgets('the top bar has a sign-out button instead of share', (
      tester,
    ) async {
      await open(tester);
      expect(find.byTooltip('Sign out'), findsOneWidget);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
      expect(find.byIcon(Icons.ios_share_rounded), findsNothing);
      // Copy page link is still available once, in the profile card.
      expect(find.text('Copy page link'), findsOneWidget);
    });

    testWidgets('tapping it signs out immediately, with no dialog', (
      tester,
    ) async {
      final (auth, _) = await open(tester);
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AlertDialog), findsNothing);
      expect(auth.signedIn, isFalse);
    });

    testWidgets('Fetch button is as tall as the shop link field', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(tester);
      await tester.tap(find.text('Add wish'));
      await tester.pumpAndSettle();
      final field = tester.getSize(find.widgetWithText(TextField, 'Shop link'));
      final button = tester.getSize(
        find.widgetWithText(OutlinedButton, 'Fetch'),
      );
      expect(button.height, closeTo(field.height, 0.5));
    });

    testWidgets('the splash preview is gone from Theme & Account', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Theme & Account'));
      await tester.pumpAndSettle();
      expect(find.text('Preview splash'), findsNothing);
      expect(find.text('Close preview'), findsNothing);
      expect(find.text('Choose your look'), findsOneWidget);
    });
  });

  group('splash', () {
    testWidgets('leaves as soon as boot finishes, with no spinner', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final api = ApiService(_Tokens());
      final auth = AuthProvider(api);
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      expect(find.text('Gifting, sorted'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await auth.boot();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Continue with Google'), findsOneWidget);
    });
  });
}
