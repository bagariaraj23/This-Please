import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../festival/festival.dart';
import '../format.dart';
import '../providers/festival_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/festival_widgets.dart';
import '../widgets/uphaar_components.dart';

/// The Event Planner tab: events you host or are going to, and a way to plan or open one.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  List<Map<String, dynamic>> _upcoming = const [];
  List<Map<String, dynamic>> _past = const [];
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
      final results = await Future.wait([
        api.getJson('/api/planner?take=30'),
        api.getJson('/api/planner?take=5&past=1'),
      ]);
      List<Map<String, dynamic>> rows(Map<String, dynamic> d) =>
          (d['events'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      if (!mounted) return;
      setState(() {
        _upcoming = rows(results[0]);
        _past = rows(results[1]);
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

  Future<void> _open(String code) async {
    await context.push('/e/$code');
    if (mounted) _load();
  }

  Future<void> _openWithCode() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _OpenSheet(),
    );
    if (code != null && mounted) _open(code);
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final planner = context.watch<FestivalProvider>().registry.planner;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(planner.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Text(planner.tab),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
          children: [
            Container(
              decoration: BoxDecoration(
                color: p.deep,
                borderRadius: BorderRadius.circular(26),
              ),
              padding: const EdgeInsets.all(24),
              child: TapBurst(
                particles: const ['🎉', '🎈', '✨', '🎊'],
                captions: planner.tapCaptions,
                captionColor: p.onDeep.withValues(alpha: 0.8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      planner.hubTitle,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: p.onDeep, fontSize: 25),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      planner.hubSubtitle,
                      style: TextStyle(
                        color: p.onDeep.withValues(alpha: 0.86),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      key: const ValueKey('plan-event'),
                      onPressed: () async {
                        await context.push('/events/new');
                        if (mounted) _load();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: p.deepAccent,
                        foregroundColor: p.deep,
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(planner.start),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _openWithCode,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.onDeep,
                        backgroundColor: Colors.transparent,
                        side: BorderSide(
                          color: p.onDeep.withValues(alpha: 0.5),
                        ),
                      ),
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('Open an invite'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text('Coming up', style: Theme.of(context).textTheme.titleLarge),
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
                    TextButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else if (_upcoming.isEmpty)
              UphaarSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(planner.emoji, style: const TextStyle(fontSize: 34)),
                    const SizedBox(height: 12),
                    Text(
                      'Nothing planned yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Plan a birthday, a wedding, an office party, a meetup or a tech event. It takes a minute.',
                      style: TextStyle(color: p.muted, height: 1.5),
                    ),
                  ],
                ),
              )
            else
              for (final e in _upcoming) ...[
                _EventCard(
                  event: e,
                  planner: planner,
                  onTap: () => _open(e['code'] as String),
                ),
                const SizedBox(height: 12),
              ],
            if (_past.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Recently',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 8),
              for (final e in _past)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${planner.kind(e['kind'] as String).emoji} ${e['title']}',
                  ),
                  subtitle: Text(formatWhen(e['startsAt'] as String)),
                  onTap: () => _open(e['code'] as String),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.planner,
    required this.onTap,
  });

  final Map<String, dynamic> event;
  final PlannerInfo planner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final kind = planner.kind(event['kind'] as String);
    final going = event['going'] as int? ?? 0;
    final headcount = event['headcount'] as int? ?? going;
    final capacity = event['capacity'] as int?;
    return UphaarSurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(kind.emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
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
              _Pill(formatWhen(event['startsAt'] as String)),
              _Pill(
                headcount > going
                    ? '$going going · $headcount with guests'
                    : '$going going',
                quiet: true,
              ),
              if (capacity != null)
                _Pill(spotsText(capacity - headcount), sage: true),
              if (event['isOrganizer'] == true) _Pill('You host', quiet: true),
              if (event['status'] == 'CANCELLED')
                _Pill('Cancelled', quiet: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.quiet = false, this.sage = false});

  final String text;
  final bool quiet;
  final bool sage;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final bg = sage ? p.sage : (quiet ? p.surfaceTint : p.primarySoft);
    final fg = sage ? p.onSage : (quiet ? p.muted : p.primary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _OpenSheet extends StatefulWidget {
  const _OpenSheet();

  @override
  State<_OpenSheet> createState() => _OpenSheetState();
}

class _OpenSheetState extends State<_OpenSheet> {
  final _text = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _go() {
    final raw = _text.text.trim();
    final fromLink = RegExp(r'/(?:e|events)/([A-Za-z0-9]{4,12})')
        .firstMatch(raw);
    final code = (fromLink?.group(1) ?? raw).toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    if (code.length < 4) {
      setState(
        () => _error = 'Enter the code, or paste the link you were sent.',
      );
      return;
    }
    Navigator.of(context).pop(code);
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
            'Open an invite',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Paste the link you were sent, or type the code.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _text,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Code or link'),
            onSubmitted: (_) => _go(),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 22),
          FilledButton(onPressed: _go, child: const Text('Open')),
        ],
      ),
    );
  }
}
