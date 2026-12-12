import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../main.dart' show safeNext;
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/uphaar_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signup = false;
  bool _busy = false;
  bool _obscure = true;
  String _error = '';

  void _switchMode() {
    _name.clear();
    _email.clear();
    _password.clear();
    setState(() {
      _signup = !_signup;
      _error = '';
      _obscure = true;
    });
  }

  void _clearError() {
    if (_error.isNotEmpty) setState(() => _error = '');
  }

  /// Where to go after signing in: the shared link that sent us here, or home.
  String get _next {
    // Standalone (as in tests) there is no router, and no link to go back to.
    final uri = GoRouter.maybeOf(context)
        ?.routerDelegate
        .currentConfiguration
        .uri;
    return safeNext(uri?.queryParameters['next']) ?? '/';
  }

  Future<void> _run(Future<void> Function() task) async {
    final target = _next;
    setState(() {
      _busy = true;
      _error = '';
    });
    context.read<AuthProvider>().clearBootError();
    try {
      await task();
      if (mounted) context.go(target);
    } catch (error) {
      if (mounted) {
        setState(() => _error = context.read<ApiService>().messageOf(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final api = context.read<ApiService>();
    final p = UphaarPalette.of(context);
    final errorMessage = _error.isNotEmpty ? _error : auth.bootError ?? '';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
              children: [
                const UphaarBrandLockup(
                  logoSize: 44,
                  titleSize: 22,
                  subtitleSize: 13,
                ),
                const SizedBox(height: 40),
                Text(
                  _signup ? 'Make room for better gifts.' : 'Good to see you.',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _signup
                      ? 'Create your page, save the things you love, and bring your people together.'
                      : 'Sign in to find your lists, share what you love, and plan something thoughtful.',
                  style: TextStyle(color: p.muted, height: 1.5),
                ),
                if (_next.startsWith('/santa/') || _next.startsWith('/s/')) ...[
                  const SizedBox(height: 20),
                  Container(
                    key: const ValueKey('santa-login-banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: p.sage,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.card_giftcard_rounded, color: p.onSage),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Sign in or create an account to join your Secret Santa.',
                            style: TextStyle(color: p.onSage, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                setState(() {
                                  _busy = true;
                                  _error = '';
                                });
                                try {
                                  final joined = await auth.signInWithGoogle();
                                  if (!joined || !context.mounted) return;
                                  final ready =
                                      auth.user?['accountReady'] != false;
                                  context.go(ready ? _next : '/welcome');
                                } catch (error) {
                                  if (context.mounted) {
                                    setState(
                                      () => _error = api.messageOf(error),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _busy = false);
                                  }
                                }
                              },
                        icon: const Icon(Icons.account_circle_outlined),
                        label: Text(
                          _busy ? 'One moment…' : 'Continue with Google',
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        child: Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Text(
                                'OR WITH EMAIL',
                                style: TextStyle(
                                  color: p.muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                      ),
                      if (_signup) ...[
                        TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Your name',
                          ),
                          onChanged: (_) => _clearError(),
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        key: ValueKey(_signup ? 'signup-email' : 'login-email'),
                        controller: _email,
                        decoration: InputDecoration(
                          labelText: _signup ? 'Email' : 'Email or name',
                        ),
                        keyboardType: _signup
                            ? TextInputType.emailAddress
                            : TextInputType.text,
                        autocorrect: false,
                        onChanged: (_) => _clearError(),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: ValueKey(
                          _signup ? 'signup-password' : 'login-password',
                        ),
                        controller: _password,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        obscureText: _obscure,
                        onChanged: (_) => _clearError(),
                      ),
                      if (_signup)
                        Padding(
                          padding: const EdgeInsets.only(top: 10, left: 4),
                          child: Text(
                            'Use at least 8 characters, with upper and lower case and a number.',
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ),
                      if (errorMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  errorMessage,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  setState(() => _error = '');
                                  auth.clearBootError();
                                },
                                icon: const Icon(Icons.close, size: 18),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () => _signup
                                    ? auth.signup(
                                        _name.text.trim(),
                                        _email.text.trim(),
                                        _password.text,
                                      )
                                    : auth.login(
                                        _email.text.trim(),
                                        _password.text,
                                      ),
                              ),
                        child: Text(
                          _signup ? 'Create account' : 'Sign in with email',
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _switchMode,
                        child: Text(
                          _signup
                              ? 'I already have an account'
                              : 'I need a new account',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
