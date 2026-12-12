import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/complete_account_screen.dart';
import 'screens/create_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'festival/festival.dart';
import 'providers/festival_provider.dart';
import 'screens/occasion_screen.dart';
import 'screens/planner_create_screen.dart';
import 'screens/planner_event_screen.dart';
import 'screens/planner_screen.dart';
import 'screens/people_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/santa_create_screen.dart';
import 'screens/santa_event_screen.dart';
import 'screens/santa_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'shell.dart';
import 'theme/uphaar_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiService(TokenStore());
  final auth = AuthProvider(api);
  final theme = ThemeProvider();
  // The bundled festival registry is small and local, so the first frame already knows the season.
  final festival = FestivalProvider(
    await FestivalRegistry.load(),
    devTools: kDebugMode || const bool.fromEnvironment('DEV_TOOLS'),
  );
  runApp(UphaarApp(api: api, auth: auth, theme: theme, festival: festival));
  unawaited(theme.load());
  unawaited(festival.load(api));
  unawaited(auth.boot());
}

/// Paths that open one thing and should survive signing in: a list, a gift exchange, or an event.
bool isLinkPath(String path) =>
    path.startsWith('/o/') ||
    path.startsWith('/s/') ||
    path.startsWith('/santa/') ||
    path.startsWith('/e/') ||
    path.startsWith('/events/');

/// Only our own link paths may be returned to after sign-in, never an outside address.
String? safeNext(String? next) {
  if (next == null || !next.startsWith('/') || next.startsWith('//')) {
    return null;
  }
  if (RegExp(r'[\\\s]').hasMatch(next)) return null;
  return isLinkPath(next) ? next : null;
}

class UphaarApp extends StatefulWidget {
  const UphaarApp({
    super.key,
    required this.api,
    required this.auth,
    this.theme,
    this.festival,
  });

  final ApiService api;
  final AuthProvider auth;
  final ThemeProvider? theme;

  /// Which festival the app is dressed for. Without one the Event Planner is always the centre.
  final FestivalProvider? festival;

  @override
  State<UphaarApp> createState() => _UphaarAppState();
}

class _UphaarAppState extends State<UphaarApp> {
  late final ThemeProvider _theme = widget.theme ?? ThemeProvider();
  late final FestivalProvider _festival =
      widget.festival ??
      FestivalProvider(FestivalRegistry.empty(), devTools: false);

  late final GoRouter _router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: widget.auth,
    redirect: (context, state) {
      final auth = widget.auth;
      final loc = state.matchedLocation;
      if (!auth.ready) {
        if (loc == '/splash') return null;
        if (isLinkPath(loc)) {
          // Hold the link while the saved session loads, then come back to it.
          final next = Uri(
            path: state.uri.path,
            queryParameters: state.uri.queryParameters.isEmpty
                ? null
                : state.uri.queryParameters,
          ).toString();
          return Uri(
            path: '/splash',
            queryParameters: {'next': next},
          ).toString();
        }
        return '/splash';
      }
      final next = safeNext(state.uri.queryParameters['next']);
      if (!auth.signedIn) {
        if (loc == '/splash') {
          if (next == null) return '/login';
          if (next.startsWith('/o/')) return next;
          return '/login?next=${Uri.encodeQueryComponent(next)}';
        }
        if (loc.startsWith('/o/')) return null;
        if (loc.startsWith('/s/') ||
            loc.startsWith('/santa/') ||
            loc.startsWith('/e/') ||
            loc.startsWith('/events/')) {
          // A Secret Santa link needs an account. After signing in, the link opens.
          return '/login?next=${Uri.encodeQueryComponent(state.uri.toString())}';
        }
        if (loc != '/login') return '/login';
        return null;
      }

      final finishing = auth.user?['accountReady'] == false;
      if (finishing && loc != '/welcome') return '/welcome';
      if (!finishing && (loc == '/splash' || loc == '/login') && next != null) {
        return next;
      }
      if (!finishing &&
          (loc == '/welcome' || loc == '/login' || loc == '/splash')) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      ShellRoute(
        builder: (_, _, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/new',
            builder: (_, state) =>
                CreateScreen(forMe: state.uri.queryParameters['for'] == 'me'),
          ),
          GoRoute(path: '/santa', builder: (_, _) => const SantaScreen()),
          GoRoute(path: '/events', builder: (_, _) => const PlannerScreen()),
          GoRoute(path: '/people', builder: (_, _) => const PeopleScreen()),
          GoRoute(path: '/me', builder: (_, _) => const ProfileScreen()),
        ],
      ),
      // Shared links look like /s/K7M2QX. The event screen lives at /santa/K7M2QX.
      GoRoute(
        path: '/s/:code',
        redirect: (_, state) => '/santa/${state.pathParameters['code']}',
      ),
      GoRoute(path: '/santa/new', builder: (_, _) => const SantaCreateScreen()),
      GoRoute(
        path: '/santa/:code',
        // Keyed by code, so a link to a different event replaces this screen
        // instead of reusing the one already showing.
        builder: (_, state) => SantaEventScreen(
          key: ValueKey('santa-${state.pathParameters['code']}'),
          code: state.pathParameters['code']!,
        ),
      ),
      // Planner links look like /e/K7M2QX.
      GoRoute(
        path: '/events/new',
        builder: (_, _) => const PlannerCreateScreen(),
      ),
      GoRoute(
        path: '/events/:code',
        redirect: (_, state) => '/e/${state.pathParameters['code']}',
      ),
      GoRoute(
        path: '/e/:code',
        builder: (_, state) => PlannerEventScreen(
          key: ValueKey('event-${state.pathParameters['code']}'),
          code: state.pathParameters['code']!,
        ),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, state) =>
                PlannerCreateScreen(code: state.pathParameters['code']),
          ),
        ],
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/welcome',
        builder: (_, _) => const CompleteAccountScreen(),
      ),
      GoRoute(
        path: '/o/:code',
        builder: (_, state) => OccasionScreen(
          key: ValueKey('list-${state.pathParameters['code']}'),
          code: state.pathParameters['code']!,
          claim: state.uri.queryParameters['claim'],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: widget.api),
        ChangeNotifierProvider.value(value: widget.auth),
        ChangeNotifierProvider.value(value: _theme),
        ChangeNotifierProvider.value(value: _festival),
      ],
      child: Consumer2<ThemeProvider, FestivalProvider>(
        builder: (context, themeProvider, festival, _) {
          // A festival, when one is in season and chosen, dresses the whole app. Otherwise the base look.
          final light = festival.palette(Brightness.light);
          final dark = festival.palette(Brightness.dark);
          return MaterialApp.router(
            title: 'Uphaar — Gifting, sorted',
            debugShowCheckedModeBanner: false,
            theme: light != null
                ? buildUphaarThemeFor(light, defaultTargetPlatform)
                : buildUphaarTheme(themeProvider.preset, defaultTargetPlatform),
            themeMode: ThemeMode.system,
            darkTheme: dark != null
                ? buildUphaarThemeFor(
                    dark,
                    defaultTargetPlatform,
                    brightness: Brightness.dark,
                  )
                : buildUphaarTheme(
                    themeProvider.preset,
                    defaultTargetPlatform,
                    brightness: Brightness.dark,
                  ),
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
