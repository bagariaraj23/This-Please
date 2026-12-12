import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/complete_account_screen.dart';
import 'screens/create_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/occasion_screen.dart';
import 'screens/people_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/santa_create_screen.dart';
import 'screens/santa_event_screen.dart';
import 'screens/santa_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_service.dart';
import 'shell.dart';
import 'theme/uphaar_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiService(TokenStore());
  final auth = AuthProvider(api);
  final theme = ThemeProvider();
  runApp(UphaarApp(api: api, auth: auth, theme: theme));
  unawaited(theme.load());
  unawaited(auth.boot());
}

class UphaarApp extends StatefulWidget {
  const UphaarApp({
    super.key,
    required this.api,
    required this.auth,
    this.theme,
  });

  final ApiService api;
  final AuthProvider auth;
  final ThemeProvider? theme;

  @override
  State<UphaarApp> createState() => _UphaarAppState();
}

class _UphaarAppState extends State<UphaarApp> {
  late final ThemeProvider _theme = widget.theme ?? ThemeProvider();

  late final GoRouter _router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: widget.auth,
    redirect: (context, state) {
      final auth = widget.auth;
      final loc = state.matchedLocation;
      if (!auth.ready) {
        if (loc == '/splash') return null;
        if (loc.startsWith('/o/')) {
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
      if (!auth.signedIn) {
        if (loc == '/splash') {
          final next = state.uri.queryParameters['next'];
          if (next != null && next.startsWith('/o/')) return next;
          return '/login';
        }
        if (loc.startsWith('/o/')) return null;
        if (loc != '/login') return '/login';
        return null;
      }

      final finishing = auth.user?['accountReady'] == false;
      if (loc == '/splash') {
        final next = state.uri.queryParameters['next'];
        if (next != null && next.startsWith('/o/')) return next;
      }
      if (finishing && loc != '/welcome') return '/welcome';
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
          GoRoute(path: '/people', builder: (_, _) => const PeopleScreen()),
          GoRoute(path: '/me', builder: (_, _) => const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: '/santa/new',
        builder: (_, _) => const SantaCreateScreen(),
      ),
      GoRoute(
        path: '/santa/:code',
        builder: (_, state) =>
            SantaEventScreen(code: state.pathParameters['code']!),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/welcome',
        builder: (_, _) => const CompleteAccountScreen(),
      ),
      GoRoute(
        path: '/o/:code',
        builder: (_, state) => OccasionScreen(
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
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp.router(
            title: 'Uphaar — Gifting, sorted',
            debugShowCheckedModeBanner: false,
            theme: buildUphaarTheme(
              themeProvider.preset,
              defaultTargetPlatform,
            ),
            themeMode: ThemeMode.system,
            darkTheme: buildUphaarTheme(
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
