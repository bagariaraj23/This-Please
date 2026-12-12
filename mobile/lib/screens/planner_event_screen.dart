import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../format.dart';
import '../providers/festival_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/festival_widgets.dart';
import '../widgets/uphaar_components.dart';

/// One event: the details, RSVPs, who is coming, the agenda, and (for the host) the checklist.
class PlannerEventScreen extends StatefulWidget {
  const PlannerEventScreen({super.key, required this.code});

  final String code;

  @override
  State<PlannerEventScreen> createState() => _PlannerEventScreenState();
}

class _PlannerEventScreenState extends State<PlannerEventScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _busy = false;
  String _error = '';
  int _guests = 0;
  final _note = TextEditingController();
  final _agendaAt = TextEditingController();
  final _agendaTitle = TextEditingController();
  final _task = TextEditingController();

  /// Ticks show at once and settle with the server (and roll back if it says no).
  List<Map<String, dynamic>> _tasks = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_note, _agendaAt, _agendaTitle, _task]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<ApiService>();
    try {
      final data = await api.getJson('/api/planner/${widget.code}');
      if (!mounted) return;
      final mine = data['myRsvp'] as Map?;
      setState(() {
        _data = data;
        _guests = (mine?['guests'] as int?) ?? _guests;
        if (_note.text.isEmpty) _note.text = (mine?['note'] as String?) ?? '';
        _tasks = [
          for (final t in (data['tasks'] as List))
            Map<String, dynamic>.from(t as Map),
        ];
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

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _run(
    Future<void> Function(ApiService api) work, {
    String? done,
  }) async {
    final api = context.read<ApiService>();
    setState(() => _busy = true);
    try {
      await work(api);
      if (!mounted) return true;
      if (done != null) _snack(done);
      await _load();
      return true;
    } catch (error) {
      if (mounted) _snack(api.messageOf(error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rsvp(String status) => _run(
    (api) => api.postJson('/api/planner/${widget.code}/rsvp', {
      'status': status,
      'guests': status == 'GOING' ? _guests : 0,
      'note': _note.text.trim(),
    }),
    done: status == 'GOING'
        ? 'See you there!'
        : status == 'MAYBE'
        ? 'Marked as maybe.'
        : 'Marked as not going.',
  );

  Future<void> _toggleTask(Map<String, dynamic> task) async {
    final id = task['id'] as String;
    final done = !(task['done'] == true);
    setState(() {
      _tasks = [
        for (final t in _tasks) t['id'] == id ? {...t, 'done': done} : t,
      ];
    });
    final api = context.read<ApiService>();
    try {
      await api.dio.patch(
        '/api/planner/${widget.code}/tasks/$id',
        data: {'done': done},
      );
    } catch (error) {
      if (mounted) {
        _snack(api.messageOf(error));
        _load();
      }
    }
  }

  Future<void> _share(String title) async {
    final link = '${AppConfig.webBaseUrl}/e/${widget.code}';
    final text = 'You are invited to "$title" 🎉\n$link';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: title));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) _snack('Invite copied. Paste it in your group chat.');
    }
  }

  Future<void> _confirmCancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this event?'),
        content: const Text(
          'Guests will no longer be able to open it or RSVP. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel event'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await _run(
      (api) => api.postJson('/api/planner/${widget.code}/cancel', {}),
      done: 'Event cancelled.',
    );
    if (done && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: Text(data?['title'] as String? ?? 'Event')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : data == null
          ? _Failure(message: _error, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
                children: _content(data),
              ),
            ),
    );
  }

  List<Widget> _content(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final planner = context.watch<FestivalProvider>().registry.planner;
    final kind = planner.kind(d['kind'] as String);
    final counts = Map<String, dynamic>.from(d['counts'] as Map);
    final going = counts['going'] as int? ?? 0;
    final headcount = counts['headcount'] as int? ?? going;
    final spotsLeft = counts['spotsLeft'] as int?;
    final mine = d['myRsvp'] as Map?;
    final organizer = d['isOrganizer'] == true;
    final cancelled = d['status'] == 'CANCELLED';
    final venue = (d['venue'] as String?) ?? '';
    final dress = (d['dressCode'] as String?) ?? '';
    final host = (d['organizer'] as Map?)?['displayName'] as String?;
    final guests = (d['guests'] as List).cast<Map>();
    final agenda = (d['agenda'] as List).cast<Map>();
    final gift = d['giftList'] as Map?;
    final full = spotsLeft == 0 && mine?['status'] != 'GOING';

    return [
      Container(
        decoration: BoxDecoration(
          color: kind.heroBg,
          borderRadius: BorderRadius.circular(26),
        ),
        padding: const EdgeInsets.all(24),
        child: TapBurst(
          particles: [kind.emoji, '✨', '🎉', '🎈'],
          captions: [kind.tagline, ...planner.tapCaptions],
          captionColor: kind.heroFg.withValues(alpha: 0.8),
          child: Column(
            key: const ValueKey('event-hero'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${kind.emoji}  ${kind.label.toUpperCase()}',
                style: TextStyle(
                  color: kind.heroAccent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                d['title'] as String,
                style: TextStyle(
                  color: kind.heroFg,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '🗓️  ${formatWhen(d['startsAt'] as String)}',
                style: TextStyle(color: kind.heroFg),
              ),
              if (venue.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('📍  $venue', style: TextStyle(color: kind.heroFg)),
              ],
              if (dress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('👗  $dress', style: TextStyle(color: kind.heroFg)),
              ],
              if (host != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Hosted by $host',
                  style: TextStyle(color: kind.heroFg.withValues(alpha: 0.8)),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Chip(
                    headcount > going
                        ? '$going going · $headcount with guests'
                        : '$going going',
                    background: kind.heroAccent,
                    foreground: kind.heroBg,
                  ),
                  if ((counts['maybe'] as int? ?? 0) > 0)
                    _Chip(
                      '${counts['maybe']} maybe',
                      background: kind.heroFg.withValues(alpha: 0.16),
                      foreground: kind.heroFg,
                    ),
                  if (spotsLeft != null)
                    _Chip(
                      spotsText(spotsLeft),
                      background: kind.heroFg.withValues(alpha: 0.16),
                      foreground: kind.heroFg,
                    ),
                  if (cancelled)
                    _Chip(
                      'Cancelled',
                      background: kind.heroFg.withValues(alpha: 0.16),
                      foreground: kind.heroFg,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      if ((d['description'] as String).trim().isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(d['description'] as String, style: const TextStyle(height: 1.55)),
      ],
      if (!cancelled) ...[
        const SizedBox(height: 24),
        UphaarSurfaceCard(
          key: const ValueKey('rsvp-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Are you coming?',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (mine != null)
                    _Chip(
                      'You said ${mine['status'] == 'GOING'
                          ? 'going'
                          : mine['status'] == 'MAYBE'
                          ? 'maybe'
                          : 'no'}',
                      background: p.sage,
                      foreground: p.onSage,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (full)
                Text(
                  'This event is full. You can still say maybe, in case a spot opens up.',
                  style: TextStyle(color: p.muted, height: 1.45),
                )
              else
                Row(
                  children: [
                    Text('Bringing', style: TextStyle(color: p.muted)),
                    const SizedBox(width: 12),
                    DropdownButton<int>(
                      key: const ValueKey('plus-ones'),
                      value: _guests,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (var n = 0; n <= 5; n++)
                          DropdownMenuItem(
                            value: n,
                            child: Text(
                              n == 0
                                  ? 'just me'
                                  : '$n ${n == 1 ? 'guest' : 'guests'}',
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _guests = v ?? 0),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLength: 140,
                decoration: const InputDecoration(
                  labelText: 'A note for the host, optional',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton(
                    key: const ValueKey('rsvp-going'),
                    onPressed: _busy || full ? null : () => _rsvp('GOING'),
                    child: const Text('I’m going'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('rsvp-maybe'),
                    onPressed: _busy ? null : () => _rsvp('MAYBE'),
                    child: const Text('Maybe'),
                  ),
                  OutlinedButton(
                    key: const ValueKey('rsvp-no'),
                    onPressed: _busy ? null : () => _rsvp('NO'),
                    child: const Text('Can’t make it'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 28),
      Text('Who is coming', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      if (d['guestListHidden'] == true)
        UphaarSurfaceCard(
          color: p.surfaceTint,
          borderColor: Colors.transparent,
          child: Text(
            'The host keeps the guest list private. $going ${going == 1 ? 'person is' : 'people are'} going.',
            style: TextStyle(color: p.muted),
          ),
        )
      else if (guests.isEmpty)
        Text('No one yet. Be the first.', style: TextStyle(color: p.muted))
      else
        UphaarSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < guests.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      UphaarPortrait(
                        name: guests[i]['displayName'] as String,
                        size: 40,
                        src: guests[i]['hasAvatar'] == true
                            ? '/api/users/${guests[i]['handle']}/avatar'
                            : '',
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${guests[i]['displayName']}${(guests[i]['guests'] as int? ?? 0) > 0 ? ' +${guests[i]['guests']}' : ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if ((guests[i]['note'] as String? ?? '').isNotEmpty)
                              Text(
                                '“${guests[i]['note']}”',
                                style: TextStyle(
                                  color: p.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      _Chip(
                        guests[i]['status'] == 'GOING' ? 'Going' : 'Maybe',
                        background: guests[i]['status'] == 'GOING'
                            ? p.sage
                            : p.surfaceTint,
                        foreground: guests[i]['status'] == 'GOING'
                            ? p.onSage
                            : p.muted,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      if (agenda.isNotEmpty || organizer) ...[
        const SizedBox(height: 28),
        Text('Agenda', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (agenda.isEmpty)
          Text(
            'Add what happens when, so guests know what to expect.',
            style: TextStyle(color: p.muted),
          )
        else
          UphaarSurfaceCard(
            key: const ValueKey('agenda'),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < agenda.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 78,
                          child: Text(
                            (agenda[i]['at'] as String).isEmpty
                                ? '·'
                                : agenda[i]['at'] as String,
                            style: TextStyle(
                              color: p.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                agenda[i]['title'] as String,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if ((agenda[i]['details'] as String).isNotEmpty)
                                Text(
                                  agenda[i]['details'] as String,
                                  style: TextStyle(
                                    color: p.muted,
                                    fontSize: 12.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (organizer)
                          IconButton(
                            tooltip: 'Remove',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: _busy
                                ? null
                                : () => _run(
                                    (api) => api.dio.delete(
                                      '/api/planner/${widget.code}/agenda/${agenda[i]['id']}',
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (organizer) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _agendaAt,
                  decoration: const InputDecoration(
                    labelText: 'Time',
                    hintText: '6:30 pm',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _agendaTitle,
                  decoration: const InputDecoration(labelText: 'What happens'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey('add-agenda'),
                onPressed: _busy
                    ? null
                    : () async {
                        if (_agendaTitle.text.trim().isEmpty) return;
                        final ok = await _run(
                          (api) => api.postJson(
                            '/api/planner/${widget.code}/agenda',
                            {
                              'at': _agendaAt.text.trim(),
                              'title': _agendaTitle.text.trim(),
                            },
                          ),
                        );
                        if (ok) {
                          _agendaAt.clear();
                          _agendaTitle.clear();
                        }
                      },
                child: const Text('Add'),
              ),
            ],
          ),
        ],
      ],
      if (gift != null) ...[
        const SizedBox(height: 24),
        UphaarSurfaceCard(
          key: const ValueKey('gift-list'),
          color: p.sage,
          borderColor: Colors.transparent,
          onTap: () => context.push('/o/${gift['code']}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GIFTS',
                style: TextStyle(
                  color: p.onSage,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                gift['title'] as String,
                style: TextStyle(
                  color: p.onSage,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'See what to bring, and claim something so it is not bought twice.',
                style: TextStyle(color: p.onSage),
              ),
            ],
          ),
        ),
      ],
      if (organizer) ...[
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                'Your checklist',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (_tasks.isNotEmpty)
              Text(
                '${_tasks.where((t) => t['done'] == true).length} of ${_tasks.length} done',
                key: const ValueKey('task-count'),
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Only you see this.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        UphaarSurfaceCard(
          key: const ValueKey('checklist'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            children: [
              if (_tasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Cake, playlist, chairs, a plan for the last guest standing.',
                    style: TextStyle(color: p.muted),
                  ),
                ),
              for (final t in _tasks)
                CheckboxListTile(
                  key: ValueKey('task-${t['id']}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  controlAffinity: ListTileControlAffinity.leading,
                  value: t['done'] == true,
                  onChanged: (_) => _toggleTask(t),
                  title: Text(
                    t['title'] as String,
                    style: TextStyle(
                      decoration: t['done'] == true
                          ? TextDecoration.lineThrough
                          : null,
                      color: t['done'] == true ? p.muted : p.ink,
                    ),
                  ),
                  secondary: IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => _run(
                      (api) => api.dio.delete(
                        '/api/planner/${widget.code}/tasks/${t['id']}',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _task,
                decoration: const InputDecoration(
                  labelText: 'New task',
                  hintText: 'Order the cake',
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('add-task'),
              onPressed: _busy
                  ? null
                  : () async {
                      if (_task.text.trim().isEmpty) return;
                      final ok = await _run(
                        (api) => api.postJson(
                          '/api/planner/${widget.code}/tasks',
                          {'title': _task.text.trim()},
                        ),
                      );
                      if (ok) _task.clear();
                    },
              child: const Text('Add'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 28),
      Wrap(
        spacing: 12,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            key: const ValueKey('share-event'),
            onPressed: () => _share(d['title'] as String),
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Share invite'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: '${AppConfig.webBaseUrl}/e/${widget.code}'),
              );
              if (mounted) _snack('Link copied.');
            },
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text('Copy link'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text:
                      '${AppConfig.webBaseUrl}/api/planner/${widget.code}/calendar',
                ),
              );
              if (mounted) {
                _snack(
                  'Calendar link copied. Open it in a browser to add the event.',
                );
              }
            },
            icon: const Icon(Icons.event_available_outlined, size: 18),
            label: const Text('Calendar link'),
          ),
        ],
      ),
      if (organizer && !cancelled) ...[
        const SizedBox(height: 16),
        Row(
          children: [
            TextButton(
              onPressed: () =>
                  context.push('/e/${widget.code}/edit').then((_) => _load()),
              child: const Text('Edit details'),
            ),
            const Spacer(),
            TextButton(
              onPressed: _busy ? null : _confirmCancel,
              child: Text(
                'Cancel this event',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      ],
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
