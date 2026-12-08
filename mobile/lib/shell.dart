import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'theme/uphaar_theme.dart';

/// Phone frame for the three main screens. Lists, a new list, and the signed-in page.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final index = path.startsWith('/new')
        ? 1
        : path.startsWith('/me')
        ? 2
        : 0;
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final p = UphaarPalette.of(context);
    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          height: ios ? 58 : 72,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.card_giftcard_outlined),
            selectedIcon: Icon(Icons.card_giftcard),
            label: 'Lists',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Create',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'You',
          ),
        ],
        onDestinationSelected: (next) {
          final auth = context.read<AuthProvider>();
          if (next != 0 && !auth.signedIn) {
            context.push('/login');
            return;
          }
          context.go(
            next == 1
                ? '/new'
                : next == 2
                ? '/me'
                : '/',
          );
        },
      ),
      ),
    );
  }
}
