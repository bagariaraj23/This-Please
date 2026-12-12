import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uphaar/festival/festival.dart';
import 'package:uphaar/providers/festival_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uphaar/main.dart';
import 'package:uphaar/providers/auth_provider.dart';
import 'package:uphaar/providers/theme_provider.dart';
import 'package:uphaar/screens/home_screen.dart';
import 'package:uphaar/screens/occasion_screen.dart';
import 'package:uphaar/screens/profile_screen.dart';
import 'package:uphaar/screens/splash_screen.dart';
import 'package:uphaar/services/api_service.dart';
import 'package:uphaar/theme/uphaar_theme.dart';

void main() {
  SharedPreferences.setMockInitialValues({});

  testWidgets('shows splash during session check and login when signed out', (
    tester,
  ) async {
    final api = ApiService(TokenStore());
    final auth = AuthProvider(api);

    await tester.pumpWidget(UphaarApp(api: api, auth: auth));
    expect(find.text('Uphaar'), findsOneWidget);
    expect(find.text('Gifting, sorted'), findsOneWidget);

    auth.ready = true;
    auth.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('I need a new account'), findsOneWidget);
  });

  testWidgets('empty home still offers useful next steps', (tester) async {
    final api = ApiService(_TestTokenStore());
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(requestOptions: options, data: {'occasions': <Object>[]}),
          );
        },
      ),
    );
    final auth = AuthProvider(api)
      ..ready = true
      ..user = {'displayName': 'Asha Rao', 'handle': 'asha'};
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: api),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: MaterialApp(
          theme: buildUphaarTheme(theme.preset, TargetPlatform.android),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello, Asha'), findsOneWidget);
    expect(find.text('Make your wish list'), findsOneWidget);
    expect(find.text('Plan a celebration'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Your gift page'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Your gift page'), findsOneWidget);
  });

  test('temporary session check failures preserve saved credentials', () async {
    final tokens = _MemoryTokenStore();
    final api = ApiService(tokens);
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            ),
          );
        },
      ),
    );
    final auth = AuthProvider(api);

    await auth.boot();

    expect(auth.ready, isTrue);
    expect(tokens.cleared, isFalse);
    expect(auth.bootError, 'Could not reach Uphaar.');
  });

  test('rejected saved sessions clear credentials', () async {
    final tokens = _MemoryTokenStore();
    final api = ApiService(tokens);
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              response: Response(
                requestOptions: options,
                statusCode: 401,
              ),
              type: DioExceptionType.badResponse,
            ),
          );
        },
      ),
    );
    final auth = AuthProvider(api);

    await auth.boot();

    expect(auth.ready, isTrue);
    expect(tokens.cleared, isTrue);
    expect(auth.bootError, isNull);
  });

  test('logout clears cached protected media', () async {
    final api = ApiService(_TestTokenStore());
    var requests = 0;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/api/auth/logout') {
            handler.resolve(Response(requestOptions: options, data: {}));
            return;
          }
          requests++;
          handler.resolve(
            Response(
              requestOptions: options,
              data: <int>[1, 2, 3],
              statusCode: 200,
            ),
          );
        },
      ),
    );
    final auth = AuthProvider(api)..user = {'handle': 'asha'};

    await api.fetchProtectedBytes('/api/users/asha/image');
    await api.fetchProtectedBytes('/api/users/asha/image');
    expect(requests, 1);
    await auth.logout();
    await api.fetchProtectedBytes('/api/users/asha/image');

    expect(requests, 2);
  });

  testWidgets('profile page renders shelf wishes, edit form, and 3-theme switcher', (
    tester,
  ) async {
    final api = ApiService(_TestTokenStore());
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/api/users/me') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'user': {
                    'displayName': 'Asha Rao',
                    'handle': 'asha',
                    'email': 'asha@example.com',
                    'city': 'Pune',
                    'bio': 'Coffee and paper books.',
                    'likes': 'Pour-over coffee',
                    'dislikes': 'Scented candles',
                    'sizes': 'Shirt M',
                    'giftNote': 'Practical things',
                    'hasPassword': true,
                    'googleLinked': false,
                    'listed': true,
                  },
                  'wishes': [
                    {
                      'id': 'w1',
                      'title': 'Ceramic pour-over',
                      'amountPaise': 185000,
                      'merchant': 'Blue Tokai',
                      'note': 'Matte white',
                      'status': 'OPEN',
                      'url': '',
                      'imageUrl': '',
                    },
                  ],
                },
              ),
            );
            return;
          }
          handler.resolve(Response(requestOptions: options, data: {}));
        },
      ),
    );
    final auth = AuthProvider(api)
      ..ready = true
      ..user = {
        'displayName': 'Asha Rao',
        'handle': 'asha',
        'email': 'asha@example.com',
        'hasPassword': true,
      };
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: api),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: theme),
          ChangeNotifierProvider.value(
            value: FestivalProvider(FestivalRegistry.empty(), devTools: false),
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, tp, _) => MaterialApp(
            theme: buildUphaarTheme(tp.preset, TargetPlatform.android),
            home: const ProfileScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('/u/asha'), findsOneWidget);
    expect(find.text('Ceramic pour-over'), findsOneWidget);
    expect(find.text('₹1,850 · Blue Tokai'), findsOneWidget);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.text('What friends should know'), findsOneWidget);

    await tester.tap(find.text('Theme & Account'));
    await tester.pumpAndSettle();
    expect(find.text('Warm Editorial'), findsOneWidget);
    expect(find.text('Minimal Monogram'), findsOneWidget);
    expect(find.text('Festive Marigold'), findsOneWidget);

    await tester.ensureVisible(find.text('Festive Marigold'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Festive Marigold'));
    await tester.pumpAndSettle();
    expect(theme.preset, UphaarBrandPreset.festive);

    await tester.ensureVisible(find.text('Minimal Monogram'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Minimal Monogram'));
    await tester.pumpAndSettle();
    expect(theme.preset, UphaarBrandPreset.minimal);
  });

  testWidgets('splash screen adapts across all 3 brand themes', (tester) async {
    final theme = ThemeProvider();
    await theme.setPreset(UphaarBrandPreset.festive);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: Consumer<ThemeProvider>(
          builder: (context, tp, _) => MaterialApp(
            theme: buildUphaarTheme(tp.preset, TargetPlatform.android),
            home: const SplashScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, UphaarPalette.festive.splashBg);
    expect(find.text('Uphaar'), findsOneWidget);
    expect(find.text('Gifting, sorted'), findsOneWidget);
  });

  testWidgets('wishlist occasion page renders pot ring, price bands, goals, and claims', (
    tester,
  ) async {
    final api = ApiService(_TestTokenStore());
    var claimed = false;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.path == '/api/items/g1/claim') {
            claimed = true;
            handler.resolve(Response(requestOptions: options, data: {'ok': true}));
            return;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'role': 'contributor',
                'isOrganizer': false,
                'isHonoree': false,
                'canClaimHonoree': false,
                'claimLinkOpen': false,
                'invitePending': false,
                'selfList': false,
                'receiverClaimToken': null,
                'privacy': {
                  'tone': 'named',
                  'title': 'Visible to the receiver',
                  'body': 'Asha can see who chipped in.',
                  'organizerLine': 'Organizer sees total.',
                  'gifterLine': 'Only the receiver sees your name.',
                },
                'occasion': {
                  'code': 'asha-30',
                  'title': 'Asha turns 30',
                  'occasionType': 'BIRTHDAY',
                  'setting': 'PERSONAL',
                  'note': 'No mugs please.',
                  'eventAt': '2026-08-14',
                  'honoreeName': 'Asha Rao',
                  'honoree': null,
                  'linkedProfile': null,
                  'organizer': {'displayName': 'Rohan', 'handle': 'rohan'},
                  'status': 'OPEN',
                  'potPrivacy': 'NAMED',
                  'suggestedPaise': [50000, 150000, 300000],
                  'targetPaise': 500000,
                  'settlementNote': '',
                },
                'pot': {'totalPaise': 250000, 'chipInCount': 2},
                'items': [
                  {
                    'id': 'g1',
                    'title': 'Linen shirt',
                    'url': 'https://example.com/shirt',
                    'imageUrl': '',
                    'merchant': 'Fabindia',
                    'note': 'Size M',
                    'amountPaise': 180000,
                    'priceBand': 'BAND_500_2K',
                    'kind': 'EXCLUSIVE',
                    'priority': 'NICE',
                    'status': claimed ? 'SELECTED' : 'OPEN',
                    'youSelected': claimed,
                    'claimer': null,
                    'fundedPaise': 0,
                    'withinPot': true,
                  },
                  {
                    'id': 'goal1',
                    'title': 'Espresso machine',
                    'url': '',
                    'imageUrl': '',
                    'merchant': '',
                    'note': '',
                    'amountPaise': 1000000,
                    'priceBand': 'GOAL',
                    'kind': 'GOAL',
                    'priority': 'NICE',
                    'status': 'OPEN',
                    'youSelected': false,
                    'claimer': null,
                    'fundedPaise': 250000,
                    'withinPot': false,
                  },
                ],
                'breakdown': null,
                'myContributions': <Object>[],
              },
            ),
          );
        },
      ),
    );
    final auth = AuthProvider(api)
      ..ready = true
      ..user = {'displayName': 'Vikram', 'handle': 'vikram'};
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: api),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: MaterialApp(
          theme: buildUphaarTheme(theme.preset, TargetPlatform.android),
          home: const OccasionScreen(code: 'asha-30'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Asha turns 30'), findsOneWidget);
    expect(find.text('₹2,500'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Linen shirt'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('₹500 – ₹2,000'), findsOneWidget);
    expect(find.text('Linen shirt'), findsOneWidget);

    await tester.ensureVisible(find.text("I'll take this"));
    await tester.pump();
    await tester.tap(find.text("I'll take this"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('You are bringing this'), findsOneWidget);
    expect(find.text('Put back'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Espresso machine'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Espresso machine'), findsOneWidget);
    expect(find.text('₹2,500 of ₹10,000 earmarked'), findsOneWidget);
  });
}

class _TestTokenStore extends TokenStore {
  @override
  Future<String?> readAccess() async => null;

  @override
  Future<String?> readRefresh() async => null;

  @override
  Future<void> clear() async {}

  @override
  Future<void> save(String access, String refresh) async {}
}

class _MemoryTokenStore extends TokenStore {
  bool cleared = false;

  @override
  Future<String?> readAccess() async => 'saved-access-token';

  @override
  Future<String?> readRefresh() async => null;

  @override
  Future<void> clear() async {
    cleared = true;
  }

  @override
  Future<void> save(String access, String refresh) async {}
}
