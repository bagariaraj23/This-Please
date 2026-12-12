import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uphaar/format.dart';
import 'package:uphaar/main.dart';
import 'package:uphaar/providers/auth_provider.dart';
import 'package:uphaar/screens/login_screen.dart';
import 'package:uphaar/screens/santa_event_screen.dart';
import 'package:uphaar/services/api_service.dart';

class _Tokens extends TokenStore {
  @override
  Future<String?> readAccess() async => 'a';
  @override
  Future<String?> readRefresh() async => 'r';
  @override
  Future<void> clear() async {}
  @override
  Future<void> save(String a, String r) async {}
}

ApiService _api() {
  final api = ApiService(_Tokens());
  api.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) {
        if (o.path.startsWith('/api/santa/K7M2QX')) {
          h.resolve(
            Response(
              requestOptions: o,
              data: {
                'preview': true,
                'code': 'K7M2QX',
                'title': 'Office Santa',
                'organizer': 'Asha',
                'joined': 3,
                'status': 'OPEN',
                'canJoin': true,
              },
            ),
          );
          return;
        }
        h.resolve(Response(requestOptions: o, data: {'occasions': <Object>[]}));
      },
    ),
  );
  return api;
}

void main() {
  group('links are only followed inside the app', () {
    test('our own paths are allowed', () {
      expect(safeNext('/s/K7M2QX'), '/s/K7M2QX');
      expect(safeNext('/santa/K7M2QX'), '/santa/K7M2QX');
      expect(safeNext('/o/some-list'), '/o/some-list');
      expect(safeNext('/s/K7M2QX?claim=1'), '/s/K7M2QX?claim=1');
    });

    test('anything else is refused', () {
      expect(safeNext(null), isNull);
      expect(safeNext(''), isNull);
      expect(safeNext('//evil.example/s/x'), isNull);
      expect(safeNext('https://evil.example/s/x'), isNull);
      expect(safeNext('javascript:alert(1)'), isNull);
      expect(safeNext('/me'), isNull);
      expect(safeNext('/login'), isNull);
      expect(safeNext('/s/x y'), isNull);
      expect(safeNext('/s/x\\y'), isNull);
    });

    test('link paths are recognised', () {
      expect(isLinkPath('/s/ABC'), isTrue);
      expect(isLinkPath('/santa/ABC'), isTrue);
      expect(isLinkPath('/o/abc'), isTrue);
      expect(isLinkPath('/'), isFalse);
      expect(isLinkPath('/santa'), isFalse);
    });
  });

  group('join codes', () {
    test('a code or any link to it gives the same code', () {
      expect(extractSantaCode('k7m2qx'), 'K7M2QX');
      expect(extractSantaCode(' K7M-2QX '), 'K7M2QX');
      expect(
        extractSantaCode('https://uphaar.apps.grok.bot/s/K7M2QX'),
        'K7M2QX',
      );
      expect(
        extractSantaCode('https://uphaar.apps.grok.bot/santa/k7m2qx?x=1'),
        'K7M2QX',
      );
      expect(extractSantaCode('uphaar://open/s/K7M2QX'), 'K7M2QX');
      expect(extractSantaCode(''), '');
    });

    test('the WhatsApp message carries a tappable link on its own line', () {
      final text = santaInviteMessage(
        'Office Santa',
        'K7M2QX',
        'https://uphaar.apps.grok.bot/',
      );
      expect(
        text.split('\n'),
        contains('https://uphaar.apps.grok.bot/s/K7M2QX'),
      );
      expect(text, contains('K7M2QX'));
      expect(text, contains('Office Santa'));
    });
  });

  group('opening a shared link', () {
    testWidgets('signed out: the link waits behind sign-in, then opens', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.binding.platformDispatcher.defaultRouteNameTestValue = '/s/K7M2QX';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      final api = _api();
      final auth = AuthProvider(api)..ready = true;
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('santa-login-banner')), findsOneWidget);
      expect(find.textContaining('join your Secret Santa'), findsOneWidget);

      // Signing in lands on the event, not on home.
      auth.user = {
        'displayName': 'Ravi',
        'handle': 'ravi',
        'accountReady': true,
      };
      auth.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byType(SantaEventScreen), findsOneWidget);
      expect(find.text('You are invited'), findsOneWidget);
      expect(find.text('Join the event'), findsOneWidget);
    });

    testWidgets('signed in: the link opens the event straight away', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.binding.platformDispatcher.defaultRouteNameTestValue = '/s/K7M2QX';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      final api = _api();
      final auth = AuthProvider(api)
        ..ready = true
        ..user = {
          'displayName': 'Ravi',
          'handle': 'ravi',
          'accountReady': true,
        };
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(SantaEventScreen), findsOneWidget);
    });

    testWidgets('the saved session loads first, then the link opens', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/santa/K7M2QX';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      final api = _api();
      final auth = AuthProvider(api); // not ready yet
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      await tester.pump();
      expect(
        find.byType(SantaEventScreen),
        findsNothing,
        reason: 'still on the splash',
      );
      auth
        ..ready = true
        ..user = {
          'displayName': 'Ravi',
          'handle': 'ravi',
          'accountReady': true,
        };
      auth.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byType(SantaEventScreen), findsOneWidget);
    });

    testWidgets('a second link replaces the event already open', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.binding.platformDispatcher.defaultRouteNameTestValue = '/s/K7M2QX';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      final calls = <String>[];
      final api = ApiService(_Tokens());
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            calls.add(o.path);
            final code = o.path.split('/').last;
            h.resolve(
              Response(
                requestOptions: o,
                data: {
                  'preview': true,
                  'code': code,
                  'title': 'Event $code',
                  'organizer': 'Asha',
                  'joined': 3,
                  'status': 'OPEN',
                  'canJoin': true,
                },
              ),
            );
          },
        ),
      );
      final auth = AuthProvider(api)
        ..ready = true
        ..user = {
          'displayName': 'Ravi',
          'handle': 'ravi',
          'accountReady': true,
        };
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      await tester.pumpAndSettle();
      expect(find.text('Event K7M2QX'), findsOneWidget);

      // Tapping a link to another event while one is open, as WhatsApp does.
      GoRouter.of(tester.element(find.byType(SantaEventScreen)))
          .go('/s/ZZZZZZ');
      await tester.pumpAndSettle();
      expect(calls, contains('/api/santa/ZZZZZZ'));
      expect(find.text('Event ZZZZZZ'), findsOneWidget);
      expect(find.text('Event K7M2QX'), findsNothing);
    });

    testWidgets('an ordinary sign-in still goes home', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = _api();
      final auth = AuthProvider(api)..ready = true;
      await tester.pumpWidget(UphaarApp(api: api, auth: auth));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('santa-login-banner')), findsNothing);
      auth.user = {
        'displayName': 'Ravi',
        'handle': 'ravi',
        'accountReady': true,
      };
      auth.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('Hello, Ravi'), findsOneWidget);
    });
  });

  group('platform setup', () {
    test('Android opens uphaar.apps.grok.bot/s and /santa links, and the uphaar:// address', () {
      final xml = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(xml, contains('android:autoVerify="true"'));
      expect(
        xml,
        contains(
          'android:scheme="https" android:host="uphaar.apps.grok.bot" android:pathPrefix="/s/"',
        ),
      );
      expect(
        xml,
        contains(
          'android:scheme="https" android:host="uphaar.apps.grok.bot" android:pathPrefix="/santa/"',
        ),
      );
      expect(xml, contains('android:scheme="uphaar" android:host="open"'));
      expect(xml, contains('android.intent.category.BROWSABLE'));
      expect(xml, contains('flutter_deeplinking_enabled'));
    });

    test('iOS knows the uphaar:// address', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('<string>uphaar</string>'));
      expect(plist, contains('FlutterDeepLinkingEnabled'));
    });
  });
}
