import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uphaar/format.dart';
import 'package:uphaar/providers/auth_provider.dart';
import 'package:uphaar/providers/theme_provider.dart';
import 'package:uphaar/screens/people_screen.dart';
import 'package:uphaar/screens/profile_screen.dart';
import 'package:uphaar/screens/santa_create_screen.dart';
import 'package:uphaar/screens/santa_event_screen.dart';
import 'package:uphaar/screens/santa_screen.dart';
import 'package:uphaar/screens/splash_screen.dart';
import 'package:uphaar/services/api_service.dart';
import 'package:uphaar/shell.dart';
import 'package:uphaar/theme/uphaar_theme.dart';
import 'package:uphaar/widgets/santa_logo.dart';
import 'package:uphaar/widgets/santa_widgets.dart';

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

typedef _Handler = Object? Function(RequestOptions o);

/// An API that answers from a map of path to JSON. Records every call.
ApiService _api(Map<String, _Handler> routes, [List<String>? calls]) {
  final api = ApiService(_Tokens());
  api.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) {
        calls?.add('${o.method} ${o.path}');
        final key = routes.keys
            .where((k) => o.path.startsWith(k))
            .fold<String?>(
              null,
              (best, k) => best == null || k.length > best.length ? k : best,
            );
        h.resolve(
          Response(
            requestOptions: o,
            data: key == null ? <String, dynamic>{} : routes[key]!(o),
          ),
        );
      },
    ),
  );
  return api;
}

Widget _host(
  ApiService api,
  Widget home, {
  Brightness brightness = Brightness.light,
  UphaarBrandPreset preset = UphaarBrandPreset.editorial,
}) {
  final theme = ThemeProvider();
  return MultiProvider(
    providers: [
      Provider.value(value: api),
      ChangeNotifierProvider.value(
        value: AuthProvider(api)
          ..ready = true
          ..user = {'displayName': 'Asha', 'handle': 'asha'},
      ),
      ChangeNotifierProvider.value(value: theme),
    ],
    child: MaterialApp(
      theme: buildUphaarTheme(
        preset,
        TargetPlatform.android,
        brightness: brightness,
      ),
      home: home,
    ),
  );
}

Map<String, dynamic> _member(
  String name, {
  bool me = false,
  bool org = false,
  String status = 'JOINED',
}) => {
  'handle': name.toLowerCase(),
  'displayName': name,
  'hasAvatar': false,
  'status': status,
  'isOrganizer': org,
  'isMe': me,
};

Map<String, dynamic> _event({
  String status = 'OPEN',
  bool organizer = true,
  int people = 3,
  Map<String, dynamic>? giftee,
  Map<String, dynamic>? santa,
  Map<String, dynamic>? chain,
}) => {
  'preview': false,
  'code': 'K7M2QX',
  'title': 'Office Santa',
  'note': 'Wrapped, please.',
  'status': status,
  'budgetPaise': 50000,
  'exchangeAt': '2026-12-24',
  'daysLeft': 12,
  'organizer': {'handle': 'asha', 'displayName': 'Asha', 'hasAvatar': false},
  'isOrganizer': organizer,
  'myStatus': 'JOINED',
  'minPeople': 3,
  'maxPeople': 30,
  'members': [
    _member('Asha', me: true, org: true),
    for (final n in ['Ravi', 'Meera', 'Karan', 'Dev'].take(people - 1))
      _member(n),
  ],
  'canDraw': organizer && status == 'OPEN' && people >= 3,
  'canReveal': organizer && status == 'DRAWN',
  'giftee': giftee,
  'santa': santa,
  'chain': chain,
};

void main() {
  group('helpers', () {
    test('dates and countdowns read naturally', () {
      expect(shortDate('2026-12-24'), '24 Dec 2026');
      expect(shortDate('nonsense'), 'nonsense');
      expect(countdownText(0), 'Today');
      expect(countdownText(1), 'Tomorrow');
      expect(countdownText(12), '12 days to go');
      expect(countdownText(-2), 'Past');
    });

    test('Christmas season is December and New Year\'s Day', () {
      expect(isChristmasSeason(DateTime(2026, 12, 1)), isTrue);
      expect(isChristmasSeason(DateTime(2026, 12, 31)), isTrue);
      expect(isChristmasSeason(DateTime(2027, 1, 1)), isTrue);
      expect(isChristmasSeason(DateTime(2027, 1, 2)), isFalse);
      expect(isChristmasSeason(DateTime(2026, 11, 30)), isFalse);
      expect(isChristmasSeason(DateTime(2026, 6, 15)), isFalse);
    });

    test('a saved theme always wins over the seasonal default', () async {
      SharedPreferences.setMockInitialValues({
        'uphaar_brand_preset': 'minimal',
      });
      final t = ThemeProvider();
      await t.load();
      expect(t.preset, UphaarBrandPreset.minimal);
    });

    test('Christmas Cheer is a real theme with light and dark looks', () {
      for (final b in Brightness.values) {
        final p = UphaarPalette.forPresetBrightness(
          UphaarBrandPreset.christmas,
          b,
        );
        expect(p.preset, UphaarBrandPreset.christmas);
        expect(p.name, 'Christmas Cheer');
      }
      expect(UphaarBrandPreset.values.length, 4);
    });
  });

  group('bottom bar', () {
    Future<GoRouter> pump(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final api = _api({});
      final auth = AuthProvider(api)
        ..ready = true
        ..user = {'displayName': 'Asha'};
      Widget page(String t) => Center(child: Text(t));
      final router = GoRouter(
        routes: [
          ShellRoute(
            builder: (_, _, child) => AppShell(child: child),
            routes: [
              GoRoute(path: '/', builder: (_, _) => page('lists page')),
              GoRoute(path: '/new', builder: (_, _) => page('create page')),
              GoRoute(path: '/santa', builder: (_, _) => page('santa page')),
              GoRoute(path: '/people', builder: (_, _) => page('people page')),
              GoRoute(path: '/me', builder: (_, _) => page('you page')),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider.value(value: api),
            ChangeNotifierProvider.value(value: auth),
          ],
          child: MaterialApp.router(
            theme: buildUphaarTheme(
              UphaarBrandPreset.christmas,
              TargetPlatform.android,
            ),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('has five tabs with Santa exactly in the centre', (
      tester,
    ) async {
      await pump(tester);
      for (final label in ['Lists', 'Create', 'Santa', 'People', 'You']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      final xs = {
        for (final l in ['Lists', 'Create', 'Santa', 'People', 'You'])
          l: tester.getCenter(find.text(l)).dx,
      };
      final ordered = xs.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      expect(ordered.map((e) => e.key), [
        'Lists',
        'Create',
        'Santa',
        'People',
        'You',
      ]);
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(
        tester.getCenter(find.byKey(const ValueKey('santa-tab'))).dx,
        closeTo(width / 2, 0.5),
      );
      expect(xs['Santa'], closeTo(width / 2, 0.5));
    });

    testWidgets('the Santa icon sits higher than the other tabs', (
      tester,
    ) async {
      await pump(tester);
      final santa = tester
          .getCenter(find.byKey(const ValueKey('santa-tab')))
          .dy;
      final lists = tester.getCenter(find.text('Lists')).dy;
      expect(santa, lessThan(lists));
      expect(find.byType(SantaLogo), findsOneWidget);
    });

    testWidgets('every tab opens its page', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('santa-tab')));
      await tester.pumpAndSettle();
      expect(find.text('santa page'), findsOneWidget);
      for (final entry in {
        'People': 'people page',
        'You': 'you page',
        'Create': 'create page',
        'Lists': 'lists page',
      }.entries) {
        await tester.tap(find.text(entry.key));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget, reason: entry.key);
      }
    });

    test('tab index follows the route', () {
      expect(AppShell.indexFor('/'), 0);
      expect(AppShell.indexFor('/new'), 1);
      expect(AppShell.indexFor('/santa'), 2);
      expect(AppShell.indexFor('/people'), 3);
      expect(AppShell.indexFor('/me'), 4);
    });
  });

  group('santa tab', () {
    final events = {
      'events': [
        {
          'code': 'AAAAAA',
          'title': 'Office Santa',
          'status': 'OPEN',
          'budgetPaise': 50000,
          'exchangeAt': '2026-12-24',
          'daysLeft': 12,
          'joined': 3,
          'role': 'ORGANIZER',
        },
        {
          'code': 'BBBBBB',
          'title': 'Family Santa',
          'status': 'DRAWN',
          'budgetPaise': null,
          'exchangeAt': null,
          'daysLeft': null,
          'joined': 5,
          'role': 'MEMBER',
        },
        {
          'code': 'CCCCCC',
          'title': 'Book Club',
          'status': 'OPEN',
          'budgetPaise': null,
          'exchangeAt': null,
          'daysLeft': null,
          'joined': 2,
          'role': 'INVITED',
        },
      ],
    };

    testWidgets('lists events and separates invites', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 6400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(_api({'/api/santa': (_) => events}), const SantaScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Secret Santa'), findsOneWidget);
      expect(find.text('Invites'), findsOneWidget);
      expect(find.text('Book Club'), findsOneWidget);
      expect(find.text('Office Santa'), findsOneWidget);
      expect(find.text('Open to join'), findsOneWidget);
      expect(find.text('Names drawn'), findsOneWidget);
      expect(find.text('12 days to go'), findsOneWidget);
      expect(find.text('₹500'), findsOneWidget);
      expect(find.text('Start an event'), findsOneWidget);
      expect(find.text('Join with a code'), findsOneWidget);
    });

    testWidgets('an empty tab invites you to start one', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        _host(
          _api({
            '/api/santa': (_) => {'events': <Object>[]},
          }),
          const SantaScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No events yet'), findsOneWidget);
    });

    testWidgets('joining with a code sends it to the API', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      final api = _api({
        '/api/santa/k7m2qx/join': (_) => {'code': 'K7M2QX'},
        '/api/santa': (_) => {'events': <Object>[]},
      }, calls);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SantaScreen()),
          GoRoute(
            path: '/santa/:code',
            builder: (_, s) => Text('event ${s.pathParameters['code']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider.value(value: api),
            ChangeNotifierProvider.value(
              value: AuthProvider(api)..ready = true,
            ),
            ChangeNotifierProvider.value(value: ThemeProvider()),
          ],
          child: MaterialApp.router(
            theme: buildUphaarTheme(
              UphaarBrandPreset.editorial,
              TargetPlatform.android,
            ),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join with a code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'k7m2qx');
      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/santa/k7m2qx/join'));
      expect(find.text('event K7M2QX'), findsOneWidget);
    });

    testWidgets('an empty code is refused without calling the server', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      await tester.pumpWidget(
        _host(
          _api({
            '/api/santa': (_) => {'events': <Object>[]},
          }, calls),
          const SantaScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join with a code'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pump();
      expect(find.text('Enter the code you were sent.'), findsOneWidget);
      expect(calls.where((c) => c.contains('/join')), isEmpty);
    });
  });

  group('create', () {
    testWidgets('validates and creates an event', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 2600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final calls = <String>[];
      Object? body;
      final api = ApiService(_Tokens());
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (o, h) {
            calls.add('${o.method} ${o.path}');
            body = o.data;
            h.resolve(Response(requestOptions: o, data: {'code': 'NEWCODE'}));
          },
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SantaCreateScreen()),
          GoRoute(
            path: '/santa/:code',
            builder: (_, s) => Text('event ${s.pathParameters['code']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [Provider.value(value: api)],
          child: MaterialApp.router(
            theme: buildUphaarTheme(
              UphaarBrandPreset.editorial,
              TargetPlatform.android,
            ),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create event'));
      await tester.pump();
      expect(find.textContaining('Give the event a name'), findsOneWidget);
      expect(calls, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, 'Event name'),
        'Office Santa 2026',
      );
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Budget per gift in rupees (₹), optional',
        ),
        '500',
      );
      await tester.tap(find.text('Create event'));
      await tester.pumpAndSettle();
      expect(calls, ['POST /api/santa']);
      expect((body as Map)['title'], 'Office Santa 2026');
      expect((body as Map)['budgetRupees'], 500);
      expect(find.text('event NEWCODE'), findsOneWidget);
    });
  });

  group('event screen', () {
    Future<void> pumpEvent(
      WidgetTester tester,
      Map<String, dynamic> data, {
      Brightness b = Brightness.light,
      List<String>? calls,
      UphaarBrandPreset preset = UphaarBrandPreset.editorial,
    }) async {
      tester.view.physicalSize = const Size(1080, 9600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          _api({'/api/santa/K7M2QX': (_) => data}, calls),
          const SantaEventScreen(code: 'K7M2QX'),
          brightness: b,
          preset: preset,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a stranger sees a preview and can join', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpEvent(tester, {
        'preview': true,
        'code': 'K7M2QX',
        'title': 'Office Santa',
        'organizer': 'Asha',
        'joined': 3,
        'status': 'OPEN',
        'canJoin': true,
      });
      expect(find.text('You are invited'), findsOneWidget);
      expect(find.textContaining('Asha is organizing'), findsOneWidget);
      expect(find.text('Join the event'), findsOneWidget);
      // Nothing about members or pairs.
      expect(find.text('Who is in · 3'), findsNothing);
    });

    testWidgets('a stranger cannot join a drawn event', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpEvent(tester, {
        'preview': true,
        'code': 'K7M2QX',
        'title': 'Office Santa',
        'organizer': 'Asha',
        'joined': 3,
        'status': 'DRAWN',
        'canJoin': false,
      });
      expect(find.text('Join the event'), findsNothing);
      expect(find.textContaining('already been drawn'), findsOneWidget);
    });

    testWidgets('organizer sees the code and cannot draw with two people', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await pumpEvent(tester, _event(people: 2));
      expect(find.byKey(const ValueKey('santa-code')), findsOneWidget);
      expect(find.text('K7M2QX'), findsOneWidget);
      expect(find.text('Who is in · 2'), findsOneWidget);
      final draw = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Draw names'),
      );
      expect(draw.onPressed, isNull);
      expect(find.textContaining('need 1 more person'), findsOneWidget);
      expect(find.text('Invite by page name'), findsOneWidget);
    });

    testWidgets('organizer can draw once three have joined', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      await pumpEvent(tester, _event(people: 3), calls: calls);
      final draw = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Draw names'),
      );
      expect(draw.onPressed, isNotNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Draw names'));
      await tester.pumpAndSettle();
      expect(find.text('Draw the names?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Draw names').last);
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/santa/K7M2QX/draw'));
    });

    testWidgets('a plain member can leave but cannot draw or invite', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await pumpEvent(tester, _event(organizer: false, people: 3));
      expect(find.text('Leave event'), findsOneWidget);
      expect(find.text('Draw names'), findsNothing);
      expect(find.text('Invite by page name'), findsNothing);
      expect(find.text('Cancel this event'), findsNothing);
    });

    Map<String, dynamic> giftee() => {
      'handle': 'karan',
      'displayName': 'Karan Shah',
      'hasAvatar': false,
      'city': 'Pune',
      'bio': '',
      'likes': 'Filter coffee',
      'dislikes': 'Scented candles',
      'sizes': 'M',
      'giftNote': 'Something useful',
      'birthdayDay': null,
      'birthdayMonth': null,
      'shelf': [
        {
          'id': 'w1',
          'title': 'Noise cancelling earbuds',
          'url': 'https://shop.example/e',
          'imageUrl': '',
          'imageType': '',
          'merchant': 'boAt',
          'note': '',
          'amountPaise': 320000,
          'priority': 'NICE',
        },
      ],
      'cluesSent': <Object>[],
      'cluesLeft': 6,
      'guessedMe': null,
    };

    Map<String, dynamic> santa() => {
      'codename': 'Jolly Snowman',
      'clues': [
        {
          'id': 'c1',
          'text': 'I know your coffee order',
          'sentAt': '2026-12-12T10:00:00Z',
        },
      ],
      'guess': null,
      'canGuess': true,
      'revealed': null,
    };

    testWidgets('after the draw you meet your giftee through a gift box', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await pumpEvent(
        tester,
        _event(status: 'DRAWN', giftee: giftee(), santa: santa()),
      );
      expect(find.text('Your giftee is waiting'), findsOneWidget);
      expect(find.byKey(const ValueKey('gift-box')), findsOneWidget);
      // The giftee is hidden until the box is opened.
      expect(find.text('Karan Shah'), findsNothing);
      expect(find.byKey(const ValueKey('giftee-card')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('gift-box')));
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('giftee-card')), findsOneWidget);
      expect(find.text('Karan Shah'), findsOneWidget);
      expect(find.text('Karan Shah’s wishlist'), findsOneWidget);
      expect(find.text('Only you can see this.'), findsOneWidget);
      expect(find.text('Noise cancelling earbuds'), findsOneWidget);
      expect(find.text('₹3,200 · boAt'), findsOneWidget);
      expect(find.text('Filter coffee'), findsOneWidget);
      // Opening is remembered, so the animation plays once.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('santa_opened_K7M2QX'), isTrue);
    });

    testWidgets('an opened gift is not wrapped again', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      await pumpEvent(
        tester,
        _event(status: 'DRAWN', giftee: giftee(), santa: santa()),
      );
      expect(find.byKey(const ValueKey('gift-box')), findsNothing);
      expect(find.byKey(const ValueKey('giftee-card')), findsOneWidget);
    });

    testWidgets('clues arrive under a codename, never a name', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      await pumpEvent(
        tester,
        _event(
          status: 'DRAWN',
          organizer: false,
          giftee: giftee(),
          santa: santa(),
        ),
      );
      expect(find.text('Clues from your Santa'), findsOneWidget);
      expect(find.text('Signed Jolly Snowman.'), findsOneWidget);
      // (The same words also appear as a suggested prompt, so look for the signed clue.)
      expect(find.text('I know your coffee order'), findsWidgets);
      expect(find.text('— Jolly Snowman'), findsOneWidget);
    });

    testWidgets('sending a clue and making a guess call the API', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      final calls = <String>[];
      await pumpEvent(
        tester,
        _event(
          status: 'DRAWN',
          organizer: false,
          giftee: giftee(),
          santa: santa(),
        ),
        calls: calls,
      );
      await tester.ensureVisible(find.text('Send clue'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Your clue'),
        'I like your taste in mugs',
      );
      await tester.tap(find.text('Send clue'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/santa/K7M2QX/clues'));

      await tester.ensureVisible(find.text('Lock in my guess'));
      // Lock-in stays off until someone is picked.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Lock in my guess'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('I think it is…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ravi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lock in my guess'));
      await tester.pumpAndSettle();
      expect(find.text('Lock in your guess?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Lock it in'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/santa/K7M2QX/guess'));
    });

    testWidgets('a locked guess cannot be changed', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      final s = santa()
        ..['canGuess'] = false
        ..['guess'] = {
          'handle': 'ravi',
          'displayName': 'Ravi',
          'hasAvatar': false,
        };
      await pumpEvent(
        tester,
        _event(status: 'DRAWN', organizer: false, giftee: giftee(), santa: s),
      );
      expect(find.textContaining('You guessed Ravi'), findsOneWidget);
      expect(find.text('Lock in my guess'), findsNothing);
    });

    testWidgets('only the organizer sees Reveal Day controls', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      await pumpEvent(
        tester,
        _event(
          status: 'DRAWN',
          organizer: true,
          giftee: giftee(),
          santa: santa(),
        ),
      );
      expect(find.text('Reveal Day'), findsOneWidget);
      expect(find.text('Reveal all Santas'), findsOneWidget);
      expect(
        find.textContaining('automatically on 24 Dec 2026'),
        findsOneWidget,
      );
    });

    testWidgets('members never see Reveal Day controls', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      await pumpEvent(
        tester,
        _event(
          status: 'DRAWN',
          organizer: false,
          giftee: giftee(),
          santa: santa(),
        ),
      );
      expect(find.text('Reveal all Santas'), findsNothing);
    });

    testWidgets('no pairs are shown before the reveal', (tester) async {
      SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
      await pumpEvent(
        tester,
        _event(status: 'DRAWN', giftee: giftee(), santa: santa()),
      );
      expect(find.text('Who gave to whom'), findsNothing);
      expect(find.textContaining('→'), findsNothing);
    });

    testWidgets('after the reveal everyone sees who gave to whom', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final s = santa()
        ..['canGuess'] = false
        ..['guess'] = {
          'handle': 'ravi',
          'displayName': 'Ravi',
          'hasAvatar': false,
        }
        ..['revealed'] = {
          'handle': 'ravi',
          'displayName': 'Ravi',
          'hasAvatar': false,
          'correct': true,
        };
      final g = giftee()..['guessedMe'] = true;
      await pumpEvent(
        tester,
        _event(
          status: 'REVEALED',
          giftee: g,
          santa: s,
          chain: {
            'pairs': [
              {
                'santa': {
                  'handle': 'asha',
                  'displayName': 'Asha',
                  'hasAvatar': false,
                },
                'giftee': {
                  'handle': 'karan',
                  'displayName': 'Karan Shah',
                  'hasAvatar': false,
                },
                'codename': 'Merry Owl',
              },
              {
                'santa': {
                  'handle': 'ravi',
                  'displayName': 'Ravi',
                  'hasAvatar': false,
                },
                'giftee': {
                  'handle': 'asha',
                  'displayName': 'Asha',
                  'hasAvatar': false,
                },
                'codename': 'Jolly Snowman',
              },
            ],
            'guessesMade': 2,
            'correctGuessers': [
              {'handle': 'asha', 'displayName': 'Asha', 'hasAvatar': false},
            ],
          },
        ),
      );
      expect(find.byKey(const ValueKey('santa-revealed')), findsOneWidget);
      expect(find.text('YOUR SECRET SANTA WAS'), findsOneWidget);
      expect(find.text('You guessed it!'), findsOneWidget);
      expect(find.textContaining('they guessed you'), findsOneWidget);
      expect(find.text('Who gave to whom'), findsOneWidget);
      expect(find.text('Asha  →  Karan Shah'), findsOneWidget);
      expect(find.text('was Jolly Snowman'), findsOneWidget);
      expect(find.textContaining('Sharp guessers: Asha'), findsOneWidget);
    });

    for (final b in Brightness.values) {
      for (final preset in UphaarBrandPreset.values) {
        testWidgets('renders in ${preset.name} ${b.name} without errors', (
          tester,
        ) async {
          SharedPreferences.setMockInitialValues({'santa_opened_K7M2QX': true});
          await pumpEvent(
            tester,
            _event(status: 'DRAWN', giftee: giftee(), santa: santa()),
            b: b,
            preset: preset,
          );
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('giftee-card')), findsOneWidget);
        });
      }
    }
  });

  group('delight', () {
    testWidgets('the gift box opens and calls back', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildUphaarTheme(
            UphaarBrandPreset.editorial,
            TargetPlatform.android,
          ),
          home: Scaffold(body: GiftBoxReveal(onOpened: () => opened++)),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('gift-box')));
      await tester.tap(
        find.byKey(const ValueKey('gift-box')),
      ); // a second tap does nothing
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('reduced motion skips the animation', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: buildUphaarTheme(
              UphaarBrandPreset.editorial,
              TargetPlatform.android,
            ),
            home: Scaffold(body: GiftBoxReveal(onOpened: () => opened++)),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('gift-box')));
      await tester.pump();
      expect(opened, 1);
      expect(find.byType(ConfettiBurst), findsNothing);
    });

    testWidgets('snow falls only when motion is allowed', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 300, height: 300, child: SnowOverlay()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CustomPaint), findsWidgets);
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(width: 300, height: 300, child: SnowOverlay()),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(SnowOverlay),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });

    testWidgets('the splash has snow only in Christmas Cheer', (tester) async {
      for (final preset in UphaarBrandPreset.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildUphaarTheme(preset, TargetPlatform.android),
            home: const SplashScreen(),
          ),
        );
        // The theme change animates, so give it time to arrive.
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byType(SnowOverlay),
          preset == UphaarBrandPreset.christmas ? findsOneWidget : findsNothing,
          reason: preset.name,
        );
      }
    });

    testWidgets(
      'Christmas Cheer shows up in the theme picker and can be chosen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(1080, 9600);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final api = _api({
          '/api/users/me': (_) => {
            'user': {
              'displayName': 'Asha',
              'handle': 'asha',
              'email': 'a@b.co',
              'hasPassword': true,
            },
            'wishes': <Object>[],
          },
        });
        final theme = ThemeProvider();
        final auth = AuthProvider(api)
          ..ready = true
          ..user = {
            'displayName': 'Asha',
            'handle': 'asha',
            'email': 'a@b.co',
            'hasPassword': true,
          };
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider.value(value: api),
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: theme),
            ],
            child: Consumer<ThemeProvider>(
              builder: (_, t, _) => MaterialApp(
                theme: buildUphaarTheme(t.preset, TargetPlatform.android),
                home: const ProfileScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Theme & Account'));
        await tester.pumpAndSettle();
        expect(find.text('Christmas Cheer'), findsOneWidget);
        await tester.ensureVisible(find.text('Christmas Cheer'));
        await tester.tap(find.text('Christmas Cheer'));
        await tester.pumpAndSettle();
        expect(theme.preset, UphaarBrandPreset.christmas);
      },
    );
  });

  group('people', () {
    testWidgets('searches and shows results', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      final api = _api({
        '/api/users/search': (_) => {
          'people': [
            {
              'handle': 'ravi',
              'displayName': 'Ravi Shah',
              'city': 'Pune',
              'hasAvatar': false,
            },
          ],
        },
      }, calls);
      await tester.pumpWidget(_host(api, const PeopleScreen()));
      expect(find.text('Type at least two letters to start.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ra');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(calls.any((c) => c.startsWith('GET /api/users/search')), isTrue);
      expect(find.text('Ravi Shah'), findsOneWidget);
      expect(find.text('Pune · /u/ravi'), findsOneWidget);
    });

    testWidgets('one letter does not search', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final calls = <String>[];
      await tester.pumpWidget(_host(_api({}, calls), const PeopleScreen()));
      await tester.enterText(find.byType(TextField), 'r');
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, isEmpty);
    });
  });
}
