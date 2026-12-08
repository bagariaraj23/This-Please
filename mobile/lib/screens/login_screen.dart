import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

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

  Future<void> _run(Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    context.read<AuthProvider>().clearBootError();
    try {
      await task();
      if (mounted) context.go('/');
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
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 32),
              children: [
                const UphaarBrandLockup(logoSize: 44, titleSize: 22, subtitleSize: 13),
                const SizedBox(height: 32),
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
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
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
                                  context.go(ready ? '/' : '/welcome');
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
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'OR WITH EMAIL',
                                style: TextStyle(
                                  color: Color(0xFF68736D),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                      ),
                      if (_signup)
                        TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Your name',
                          ),
                          onChanged: (_) => _clearError(),
                          textCapitalization: TextCapitalization.words,
                        ),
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
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Use at least 8 characters, with upper and lower case and a number.',
                            style: TextStyle(
                              color: Color(0xFF68736D),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      if (errorMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  errorMessage,
                                  style: const TextStyle(
                                    color: Color(0xFF9A4632),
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
                      const SizedBox(height: 14),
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
