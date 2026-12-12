import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/santa_logo.dart';
import '../widgets/santa_widgets.dart';
import '../widgets/uphaar_components.dart';

String santaStatusLabel(String status) {
  switch (status) {
    case 'OPEN':
      return 'Open to join';
    case 'DRAWN':
      return 'Names drawn';
    case 'REVEALED':
      return 'Revealed';
    default:
      return 'Cancelled';
  }
}

/// The Secret Santa tab: events you run or have joined, and a way to start or join one.
class SantaScreen extends StatefulWidget {
  const SantaScreen({super.key});

  @override
  State<SantaScreen> createState() => _SantaScreenState();
}

class _SantaScreenState extends State<SantaScreen> {
  List<Map<String, dynamic>> _events = const [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiService>();
    try {
      final data = await api.getJson('/api/santa');
      if (!mounted) return;
      setState(() {
        _events = (data['events'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _loading = false;
        _error = '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = api.messageOf(error);
        _loading = false;
      });
    }
  }

  Future<void> _joinWithCode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _JoinSheet(),
    );
    if (code == null || !mounted) return;
    await context.push('/santa/$code');
    if (mounted) _load();
  }

  Future<void> _openEvent(String code) async {
    await context.push('/santa/$code');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final christmas =
        context.watch<ThemeProvider>().preset == UphaarBrandPreset.christmas;
    final invites = _events.where((e) => e['role'] == 'INVITED').toList();
    final mine = _events.where((e) => e['role'] != 'INVITED').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SantaLogo(size: 30),
            SizedBox(width: 10),
            Text('Secret Santa'),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
          children: [
            _Hero(
              snow: christmas,
              onStart: () async {
                await context.push('/santa/new');
                if (mounted) _load();
              },
              onJoin: _joinWithCode,
            ),
            const SizedBox(height: 28),
            if (invites.isNotEmpty) ...[
              Text('Invites', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final e in invites) ...[
                _EventCard(
                  event: e,
                  onTap: () => _openEvent(e['code'] as String),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
            ],
            Text('Your events', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error.isNotEmpty)
              UphaarSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_error),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else if (mine.isEmpty)
              UphaarSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SantaLogo(size: 44),
                    const SizedBox(height: 14),
                    Text(
                      'No events yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Start one for your office, family or friends, or join with a code someone sent you.',
                      style: TextStyle(color: p.muted, height: 1.5),
                    ),
                  ],
                ),
              )
            else
              for (final e in mine) ...[
                _EventCard(
                  event: e,
                  onTap: () => _openEvent(e['code'] as String),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.onStart,
    required this.onJoin,
    required this.snow,
  });

  final VoidCallback onStart;
  final VoidCallback onJoin;
  final bool snow;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        color: p.deep,
        padding: const EdgeInsets.all(24),
        child: Stack(
          children: [
            if (snow) const Positioned.fill(child: SnowOverlay(flakes: 22)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFFBF6),
                        shape: BoxShape.circle,
                      ),
                      child: const SantaLogo(size: 46),
                    ),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Draw names. Keep it secret.',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(color: p.onDeep, fontSize: 25),
                ),
                const SizedBox(height: 8),
                Text(
                  'Everyone gets one person to gift. Only you know who, and only your Santa sees your wishlist.',
                  style: TextStyle(
                    color: p.onDeep.withValues(alpha: 0.86),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: onStart,
                      style: FilledButton.styleFrom(
                        backgroundColor: p.deepAccent,
                        foregroundColor: p.deep,
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Start an event'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: onJoin,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.onDeep,
                        backgroundColor: Colors.transparent,
                        side: BorderSide(
                          color: p.onDeep.withValues(alpha: 0.5),
                        ),
                      ),
                      icon: const Icon(Icons.vpn_key_outlined),
                      label: const Text('Join with a code'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onTap});

  final Map<String, dynamic> event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final status = event['status'] as String? ?? 'OPEN';
    final days = event['daysLeft'] as int?;
    final budget = event['budgetPaise'] as int?;
    final invited = event['role'] == 'INVITED';
    final joined = event['joined'] as int? ?? 0;
    return UphaarSurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  event['title'] as String? ?? '',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (invited)
                const SantaChip(
                  label: 'You are invited',
                  icon: Icons.mail_outline_rounded,
                )
              else
                SantaChip(
                  label: santaStatusLabel(status),
                  icon: status == 'OPEN'
                      ? Icons.group_add_outlined
                      : status == 'DRAWN'
                      ? Icons.lock_outline_rounded
                      : Icons.celebration_outlined,
                ),
              SantaChip(
                label: '$joined joined',
                icon: Icons.people_outline_rounded,
                background: p.surfaceTint,
                foreground: p.muted,
              ),
              if (days != null && status != 'REVEALED')
                SantaChip(
                  label: countdownText(days),
                  icon: Icons.schedule_rounded,
                  background: p.sage,
                  foreground: p.onSage,
                ),
              if (budget != null)
                SantaChip(
                  label: inr(budget),
                  icon: Icons.sell_outlined,
                  background: p.surfaceTint,
                  foreground: p.muted,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _JoinSheet extends StatefulWidget {
  const _JoinSheet();

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    // A pasted link works as well as the code.
    final text = extractSantaCode(_code.text);
    if (text.isEmpty) {
      setState(() => _error = 'Enter the code you were sent.');
      return;
    }
    final api = context.read<ApiService>();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final data = await api.postJson(
        '/api/santa/${Uri.encodeComponent(text)}/join',
        {},
      );
      if (mounted) Navigator.of(context).pop(data['code'] as String);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = api.messageOf(error);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        32 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Join a Secret Santa',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Enter the 6-letter code, or paste the link you were sent.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(
              fontSize: 22,
              letterSpacing: 4,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(labelText: 'Code or link'),
            onSubmitted: (_) => _join(),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _join,
            child: Text(_busy ? 'Joining…' : 'Join'),
          ),
        ],
      ),
    );
  }
}
