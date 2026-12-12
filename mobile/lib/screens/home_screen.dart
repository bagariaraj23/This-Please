import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/santa_logo.dart';
import '../widgets/uphaar_components.dart';
import '../widgets/uphaar_logo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _rows = const [];
  String _error = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.signedIn) {
      if (!mounted) return;
      setState(() {
        _rows = const [];
        _loading = false;
      });
      return;
    }

    try {
      final data = await context.read<ApiService>().getJson('/api/occasions');
      final list = (data['occasions'] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _rows = list;
        _loading = false;
        _error = '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = context.read<ApiService>().messageOf(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = UphaarPalette.of(context);
    final displayName = auth.user?['displayName'] as String? ?? 'friend';
    final firstName = displayName.split(' ').first;
    final handle = auth.user?['handle'] as String? ?? '';
    final hasAvatar = auth.user?['hasAvatar'] == true;

    return Scaffold(
      appBar: AppBar(
        title: const UphaarBrandLockup(
          logoSize: 34,
          titleSize: 19,
          subtitleSize: 11.5,
        ),
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => context.go('/me'),
              child: Tooltip(
                message: 'Your page',
                child: UphaarPortrait(
                  name: displayName,
                  src: hasAvatar && handle.isNotEmpty
                      ? '/api/users/$handle/avatar'
                      : '',
                  size: 36,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(
                    'YOUR LITTLE CIRCLE',
                    style: TextStyle(
                      color: p.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hello, $firstName',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Make giving feel personal, from the very first idea.',
                    style: TextStyle(color: p.muted, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  _HomeHero(onMakeList: () => context.go('/new?for=me')),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your lists',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (_rows.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => context.go('/new'),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('New'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 22),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error.isNotEmpty)
                    _MessageCard(
                      icon: Icons.cloud_off_outlined,
                      title: 'Your lists could not load',
                      message: _error,
                      action: TextButton(
                        onPressed: _load,
                        child: const Text('Try again'),
                      ),
                    )
                  else if (_rows.isEmpty)
                    _MessageCard(
                      icon: Icons.card_giftcard_outlined,
                      title: 'A fresh page, full of possibility',
                      message: 'Create a wish list or plan a celebration. Anything you make or join will show up here.',
                      action: FilledButton.tonal(
                        onPressed: () => context.go('/new'),
                        child: const Text('Plan a celebration'),
                      ),
                    )
                  else
                    for (final row in _rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: UphaarSurfaceCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          radius: 18,
                          onTap: () => context.push('/o/${row['code']}'),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      row['title'] as String? ??
                                          'Untitled list',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'For ${row['honoreeName'] ?? 'the group'} · '
                                      '${row['potPrivacy'] == 'ANONYMOUS' ? 'Anonymous pot' : 'Visible to the receiver'}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    inr((row['totalPaise'] as num?) ?? 0),
                                    style: TextStyle(
                                      color: p.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: p.muted,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  const SizedBox(height: 18),
                  UphaarSurfaceCard(
                    color: p.sage,
                    borderColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    onTap: () => context.go('/me'),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: p.card,
                          child: Icon(
                            Icons.auto_awesome_outlined,
                            color: p.onSage,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your gift page',
                                style: TextStyle(
                                  color: p.onSage,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                handle.isEmpty
                                    ? 'Add a few details so friends know what you love.'
                                    : '@$handle · Tell people what makes a good gift.',
                                style: TextStyle(
                                  color: p.onSage.withValues(alpha: 0.85),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_rounded, color: p.onSage),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (context.watch<ThemeProvider>().preset ==
              UphaarBrandPreset.christmas)
            const Positioned.fill(child: SnowOverlay(flakes: 22)),
        ],
      ),
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.onMakeList});

  final VoidCallback onMakeList;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: p.deep,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.card_giftcard_rounded, color: p.deepAccent, size: 30),
          const SizedBox(height: 14),
          Text(
            'Start with what you love.',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: p.onDeep, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Save the things you would be happy to receive. Share your page, and let your people choose well.',
            style: TextStyle(
              color: p.onDeep.withValues(alpha: 0.86),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onMakeList,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Make your wish list'),
            style: FilledButton.styleFrom(
              backgroundColor: p.deepAccent,
              foregroundColor: p.deep,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: p.primary, size: 26),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(message, style: TextStyle(color: p.muted, height: 1.5)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: action),
        ],
      ),
    );
  }
}
