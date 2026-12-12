import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/festival_provider.dart';
import 'theme/uphaar_theme.dart';
import 'widgets/festival_mark.dart';

/// Phone frame for the main screens: Lists, Create, the centre (the festival in season, or the Event Planner), People, You.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  static int indexFor(String path) {
    if (path.startsWith('/new')) return 1;
    if (path.startsWith('/santa') ||
        path.startsWith('/events') ||
        path.startsWith('/e/')) {
      return 2;
    }
    if (path.startsWith('/people')) return 3;
    if (path.startsWith('/me')) return 4;
    return 0;
  }

  static const _paths = ['/', '/new', '/santa', '/people', '/me'];

  /// The centre goes to the festival's hub in season, and to the Event Planner the rest of the year.
  static String centrePath(bool inSeason) => inSeason ? '/santa' : '/events';

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final index = indexFor(path);
    final festival = context.watch<FestivalProvider>();
    return Scaffold(
      body: child,
      bottomNavigationBar: _UphaarNavBar(
        index: index,
        label: festival.centreLabel,
        disc: CentreDisc(
          festival: festival.active,
          plannerEmoji: festival.registry.planner.emoji,
          size: 58,
          selected: index == 2,
        ),
        onSelected: (next) {
          final auth = context.read<AuthProvider>();
          if (next != 0 && !auth.signedIn) {
            context.push('/login');
            return;
          }
          if (next == 2) {
            context.go(
              centrePath(context.read<FestivalProvider>().active != null),
            );
            return;
          }
          context.go(_paths[next]);
        },
      ),
    );
  }
}

class _UphaarNavBar extends StatelessWidget {
  const _UphaarNavBar({
    required this.index,
    required this.label,
    required this.disc,
    required this.onSelected,
  });

  final int index;
  final String label;
  final Widget disc;
  final ValueChanged<int> onSelected;

  static const _overhang = 24.0;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final barHeight = ios ? 58.0 : 66.0;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: barHeight + _overhang,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: barHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.card,
                    border: Border(top: BorderSide(color: p.border)),
                  ),
                  child: Row(
                    children: [
                      _NavItem(
                        label: 'Lists',
                        icon: Icons.card_giftcard_outlined,
                        selectedIcon: Icons.card_giftcard,
                        selected: index == 0,
                        onTap: () => onSelected(0),
                      ),
                      _NavItem(
                        label: 'Create',
                        icon: Icons.add_circle_outline,
                        selectedIcon: Icons.add_circle,
                        selected: index == 1,
                        onTap: () => onSelected(1),
                      ),
                      // The centre slot belongs to the raised Santa below.
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: index == 2
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: index == 2 ? p.primary : p.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _NavItem(
                        label: 'People',
                        icon: Icons.people_outline,
                        selectedIcon: Icons.people,
                        selected: index == 3,
                        onTap: () => onSelected(3),
                      ),
                      _NavItem(
                        label: 'You',
                        icon: Icons.person_outline,
                        selectedIcon: Icons.person,
                        selected: index == 4,
                        onTap: () => onSelected(4),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: Semantics(
                    button: true,
                    selected: index == 2,
                    label: label,
                    child: GestureDetector(
                      key: const ValueKey('santa-tab'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelected(2),
                      child: disc,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: selected ? p.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 24,
                  color: selected ? p.primary : p.muted,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? p.ink : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
