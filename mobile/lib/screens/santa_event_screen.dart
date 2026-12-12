import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../format.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/santa_logo.dart';
import '../widgets/festival_widgets.dart';
import '../widgets/santa_widgets.dart';
import '../widgets/uphaar_components.dart';
import '../festival/festival.dart';
import 'santa_screen.dart' show santaStatusLabel;

/// One gift exchange, from joining through the draw to the reveal. The words, colours and twist come from the
/// festival it was made for (Secret Santa, a Diwali Gift Swap, Holi Colour Swap, ...).
class SantaEventScreen extends StatefulWidget {
  const SantaEventScreen({super.key, required this.code});

  final String code;

  @override
  State<SantaEventScreen> createState() => _SantaEventScreenState();
}

class _SantaEventScreenState extends State<SantaEventScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _busy = false;
  String _error = '';
  bool _opened = false;
  bool _confetti = false;
  final _handle = TextEditingController();
  final _clue = TextEditingController();
  String? _guessHandle;

  ExchangeVariant get _v => ExchangeVariant.fromJson(_data?['variant']);
  FestivalCopy get _t => _v.copy;

  static String _cap(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  Widget _mark(double size) => _v.drawnMark
      ? SantaLogo(size: size)
      : SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Text(
              _v.emoji,
              style: TextStyle(fontSize: size * 0.72, height: 1),
            ),
          ),
        );

  String get _openedKey => 'santa_opened_${widget.code}';
  String get _confettiKey => 'santa_confetti_${widget.code}';

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    _handle.dispose();
    _clue.dispose();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    final api = context.read<ApiService>();
    try {
      final data = await api.getJson('/api/santa/${widget.code}');
      final prefs = await SharedPreferences.getInstance();
      final opened = prefs.getBool(_openedKey) ?? false;
      var confetti = false;
      if (data['status'] == 'REVEALED' && data['preview'] != true) {
        confetti = !(prefs.getBool(_confettiKey) ?? false);
        if (confetti) await prefs.setBool(_confettiKey, true);
      }
      if (!mounted) return;
      setState(() {
        _data = data;
        _opened = opened;
        _confetti = confetti && first;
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

  /// Runs an action, then reloads. Shows the server's message when it refuses.
  Future<bool> _act(
    String path,
    Map<String, dynamic> body, {
    String? done,
  }) async {
    final api = context.read<ApiService>();
    setState(() => _busy = true);
    try {
      await api.postJson('/api/santa/${widget.code}/$path', body);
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

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _markOpened() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openedKey, true);
    if (mounted) setState(() => _opened = true);
  }

  /// Opens the phone's share sheet (WhatsApp and friends). The link opens the app if it is
  /// installed and the website if it is not. Falls back to copying where sharing is not available.
  Future<void> _share(String title, String code) async {
    final text = santaInviteMessage(
      title,
      code,
      AppConfig.webBaseUrl,
      eventName: _t.event,
      emoji: _v.emoji,
      tab: _t.tab,
    );
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: '${_t.event}: $title'),
      );
    } catch (_) {
      await _copy(text, 'Invite copied. Paste it in your group chat.');
    }
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _snack(message);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          data == null ? 'Gift exchange' : data['title'] as String? ?? _t.event,
        ),
      ),
      body: Stack(
        children: [
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (data == null)
            _ErrorView(message: _error, onRetry: () => _load())
          else
            RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
                children: [
                  if (data['preview'] == true)
                    ..._preview(data)
                  else
                    ..._member(data),
                ],
              ),
            ),
          if (!_loading) const Positioned.fill(child: FestivalFx()),
          if (_confetti)
            Positioned.fill(
              child: ConfettiBurst(
                onDone: () {
                  if (mounted) setState(() => _confetti = false);
                },
              ),
            ),
        ],
      ),
    );
  }

  // ---------- A stranger with a code ----------

  List<Widget> _preview(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final canJoin = d['canJoin'] == true;
    return [
      const SizedBox(height: 8),
      Center(child: _mark(84)),
      const SizedBox(height: 18),
      Text(
        'You are invited',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        '${d['organizer']} is organizing “${d['title']}”. ${d['joined']} joined so far.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.muted, height: 1.5),
      ),
      const SizedBox(height: 28),
      if (canJoin)
        FilledButton.icon(
          onPressed: _busy ? null : () => _act('join', {}, done: 'You are in!'),
          icon: const Icon(Icons.card_giftcard_rounded),
          label: Text(_busy ? 'Joining…' : 'Join the event'),
        )
      else
        UphaarSurfaceCard(
          color: p.surfaceTint,
          child: Text(
            d['status'] == 'OPEN'
                ? 'This event is full.'
                : 'The names have already been drawn, so no one else can join.',
          ),
        ),
    ];
  }

  // ---------- A member ----------

  List<Widget> _member(Map<String, dynamic> d) {
    final status = d['status'] as String;
    return [
      _header(d),
      const SizedBox(height: 20),
      if (d['myStatus'] == 'INVITED') ..._invited(d),
      if (d['myStatus'] != 'INVITED' && status == 'OPEN') ..._open(d),
      if (d['myStatus'] != 'INVITED' && status == 'DRAWN') ..._drawn(d),
      if (d['myStatus'] != 'INVITED' && status == 'REVEALED') ..._revealed(d),
    ];
  }

  Widget _header(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final status = d['status'] as String;
    final days = d['daysLeft'] as int?;
    final budget = d['budgetPaise'] as int?;
    final exchange = d['exchangeAt'] as String?;
    final note = (d['note'] as String? ?? '').trim();
    return UphaarSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SantaChip(
                label: santaStatusLabel(status),
                icon: status == 'OPEN'
                    ? Icons.group_add_outlined
                    : status == 'DRAWN'
                    ? Icons.lock_outline_rounded
                    : Icons.celebration_outlined,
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
                  label: 'Budget ${inr(budget)}',
                  icon: Icons.sell_outlined,
                  background: p.surfaceTint,
                  foreground: p.muted,
                ),
            ],
          ),
          if (exchange != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 18, color: p.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Exchange on ${shortDate(exchange)}',
                    style: TextStyle(color: p.muted),
                  ),
                ),
              ],
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(note, style: const TextStyle(height: 1.5)),
          ],
        ],
      ),
    );
  }

  List<Widget> _invited(Map<String, dynamic> d) {
    return [
      UphaarSurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${(d['organizer'] as Map)['displayName']} invited you.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _act('join', {}, done: 'You are in!'),
                    child: const Text('Join'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final ok = await _act('leave', {});
                            if (ok && mounted) context.pop();
                          },
                    child: const Text('Decline'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  // ---------- Before the draw ----------

  List<Widget> _open(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final organizer = d['isOrganizer'] == true;
    final members = (d['members'] as List).cast<Map>();
    final joined = members.where((m) => m['status'] == 'JOINED').length;
    final need = (d['minPeople'] as int) - joined;
    final code = d['code'] as String;
    return [
      UphaarSurfaceCard(
        color: p.deep,
        borderColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'JOIN CODE',
              style: TextStyle(
                color: p.deepAccent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              code,
              key: const ValueKey('santa-code'),
              style: TextStyle(
                color: p.onDeep,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: 8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Share it with everyone who should be in the draw.',
              style: TextStyle(color: p.onDeep.withValues(alpha: 0.85)),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  key: const ValueKey('share-invite'),
                  onPressed: () => _share(d['title'] as String, code),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.deepAccent,
                    foregroundColor: p.deep,
                  ),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text('Share invite'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      _copy('${AppConfig.webBaseUrl}/s/$code', 'Link copied.'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.onDeep,
                    backgroundColor: Colors.transparent,
                    side: BorderSide(color: p.onDeep.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('Copy link'),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      _membersCard(d, members, canRemove: organizer),
      if (organizer) ...[
        const SizedBox(height: 24),
        _inviteBox(),
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: _busy || d['canDraw'] != true
              ? null
              : () async {
                  final ok = await _confirm(
                    'Draw the names?',
                    'Everyone gets one person to gift. This locks the event and cannot be redone.',
                    'Draw names',
                  );
                  if (ok) {
                    await _act(
                      'draw',
                      {},
                      done: 'Names drawn. Time for secrets!',
                    );
                  }
                },
          icon: const Icon(Icons.shuffle_rounded),
          label: Text(_busy ? 'Working…' : 'Draw names'),
        ),
        if (d['canDraw'] != true)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              need > 0
                  ? 'You need $need more ${need == 1 ? 'person' : 'people'} to join before you can draw.'
                  : 'Waiting for people to join.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted),
            ),
          ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _cancelEvent,
          child: Text(
            'Cancel this event',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ] else ...[
        const SizedBox(height: 24),
        _shelfTip(),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () async {
                  final ok = await _confirm(
                    'Leave this event?',
                    'You can rejoin with the code until the names are drawn.',
                    'Leave',
                  );
                  if (!ok) return;
                  final left = await _act('leave', {});
                  if (left && mounted) context.pop();
                },
          child: const Text('Leave event'),
        ),
      ],
    ];
  }

  Future<void> _cancelEvent() async {
    final ok = await _confirm(
      'Cancel this event?',
      'Everything is deleted, including the draw. This cannot be undone.',
      'Cancel event',
    );
    if (!ok) return;
    final done = await _act('cancel', {});
    if (done && mounted) context.pop();
  }

  Widget _shelfTip() {
    final p = UphaarPalette.of(context);
    return UphaarSurfaceCard(
      color: p.sage,
      borderColor: Colors.transparent,
      onTap: () => context.go('/me'),
      child: Row(
        children: [
          Icon(Icons.favorite_border_rounded, color: p.onSage),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Add a few wishes to your shelf. Once names are drawn, only your ${_t.giver} will see them.',
              style: TextStyle(color: p.onSage, height: 1.45),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.onSage),
        ],
      ),
    );
  }

  Widget _membersCard(
    Map<String, dynamic> d,
    List<Map> members, {
    required bool canRemove,
  }) {
    final p = UphaarPalette.of(context);
    final joined = members.where((m) => m['status'] == 'JOINED').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Who is in · $joined',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        UphaarSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < members.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _memberRow(
                  members[i],
                  canRemove: canRemove && members[i]['isOrganizer'] != true,
                  p: p,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _memberRow(
    Map m, {
    required bool canRemove,
    required UphaarPalette p,
  }) {
    final handle = m['handle'] as String;
    final name = m['displayName'] as String;
    final invited = m['status'] == 'INVITED';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          UphaarPortrait(
            name: name,
            size: 40,
            src: m['hasAvatar'] == true ? '/api/users/$handle/avatar' : '',
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m['isMe'] == true ? '$name (you)' : name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (m['isOrganizer'] == true || invited)
                  Text(
                    invited ? 'Invited, not joined yet' : 'Organizer',
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
              ],
            ),
          ),
          if (canRemove)
            PopupMenuButton<String>(
              tooltip: 'Manage',
              onSelected: (_) async {
                final ok = await _confirm(
                  'Remove $name?',
                  'They will be taken out of the event.',
                  'Remove',
                );
                if (ok) {
                  await _act('members', {
                    'handle': handle,
                  }, done: '$name was removed.');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'remove', child: Text('Remove')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _inviteBox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Invite by page name',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'For people who chose to be found. Anyone else can join with the code.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TextField(
                  controller: _handle,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Page name, like asha',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () async {
                        final text = _handle.text.trim();
                        if (text.length < 2) return;
                        final ok = await _act('invite', {
                          'handle': text,
                        }, done: 'Invite sent.');
                        if (ok) _handle.clear();
                      },
                child: const Text('Invite'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------- Names drawn ----------

  List<Widget> _drawn(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final giftee = d['giftee'] as Map?;
    final santa = d['santa'] as Map?;
    final organizer = d['isOrganizer'] == true;
    final members = (d['members'] as List).cast<Map>();
    return [
      if (giftee == null)
        UphaarSurfaceCard(
          child: Text(
            'You are not part of this draw.',
            style: TextStyle(color: p.muted),
          ),
        )
      else if (!_opened)
        UphaarSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
          child: GiftBoxReveal(onOpened: _markOpened, title: _t.giftBoxTitle),
        )
      else
        _gifteeCard(d, giftee),
      if (giftee != null && _opened) ...[
        const SizedBox(height: 28),
        _sendClues(giftee),
      ],
      if (santa != null) ...[
        const SizedBox(height: 28),
        _cluesReceived(santa),
        const SizedBox(height: 28),
        _guessBox(santa, members),
      ],
      if (organizer) ...[
        const SizedBox(height: 32),
        _revealControls(d),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : _cancelEvent,
          child: Text(
            'Cancel this event',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ];
  }

  Widget _revealControls(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final exchange = d['exchangeAt'] as String?;
    return UphaarSurfaceCard(
      color: p.deep,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t.reveal,
            style: TextStyle(
              color: p.onDeep,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            exchange == null
                ? 'When everyone has exchanged gifts, reveal who gave to whom.'
                : 'Everyone is revealed automatically on ${shortDate(exchange)}, or you can do it now.',
            style: TextStyle(
              color: p.onDeep.withValues(alpha: 0.86),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final ok = await _confirm(
                      'Reveal everyone?',
                      'Every ${_t.giver} is shown to the whole group. This cannot be undone.',
                      'Reveal',
                    );
                    if (ok) await _act('reveal', {});
                  },
            style: FilledButton.styleFrom(
              backgroundColor: p.deepAccent,
              foregroundColor: p.deep,
            ),
            icon: const Icon(Icons.celebration_outlined),
            label: const Text('Reveal everyone'),
          ),
        ],
      ),
    );
  }

  Widget _gifteeCard(Map<String, dynamic> d, Map g) {
    final p = UphaarPalette.of(context);
    final name = g['displayName'] as String;
    final handle = g['handle'] as String;
    final budget = d['budgetPaise'] as int?;
    final shelf = (g['shelf'] as List).cast<Map>();
    Widget fact(String label, String? value) {
      final text = (value ?? '').trim();
      if (text.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: p.muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(height: 1.45)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UphaarSurfaceCard(
          key: const ValueKey('giftee-card'),
          color: p.primarySoft,
          borderColor: Colors.transparent,
          child: Row(
            children: [
              UphaarPortrait(
                name: name,
                size: 64,
                src: g['hasAvatar'] == true ? '/api/users/$handle/avatar' : '',
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOU ARE SANTA FOR',
                      style: TextStyle(
                        color: p.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if ((g['city'] as String).isNotEmpty)
                      Text(
                        g['city'] as String,
                        style: TextStyle(color: p.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          budget == null
              ? 'Shh. They must not find out it is you.'
              : 'Keep it near ${inr(budget)}. Shh, they must not find out it is you.',
          style: TextStyle(color: p.muted, height: 1.45),
        ),
        const SizedBox(height: 22),
        Text('$name’s wishlist', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Only you can see this.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        UphaarSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              fact('Likes', g['likes'] as String?),
              fact('Please don’t get', g['dislikes'] as String?),
              fact('Sizes', g['sizes'] as String?),
              fact('A good gift', g['giftNote'] as String?),
              fact('About', g['bio'] as String?),
              if (shelf.isEmpty &&
                  ((g['likes'] as String).isEmpty &&
                      (g['giftNote'] as String).isEmpty))
                Text(
                  '$name has not added anything yet. A ${_t.clue} might nudge them to.',
                  style: TextStyle(color: p.muted),
                ),
              for (var i = 0; i < shelf.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _shelfRow(shelf[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _shelfRow(Map w) {
    final p = UphaarPalette.of(context);
    final imageType = (w['imageType'] as String?) ?? '';
    final src = imageType.isNotEmpty
        ? '/api/items/${w['id']}/image'
        : (w['imageUrl'] as String? ?? '');
    final price = w['amountPaise'] as int? ?? 0;
    final merchant = (w['merchant'] as String?) ?? '';
    final url = (w['url'] as String?) ?? '';
    final fallback = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: p.surfaceTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.card_giftcard_rounded, color: p.primary),
    );
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: UphaarMediaImage(
            src: src,
            width: 52,
            height: 52,
            fallback: fallback,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                w['title'] as String? ?? '',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                [
                  if (price > 0) inr(price),
                  if (merchant.isNotEmpty) merchant,
                ].join(' · '),
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        if (url.isNotEmpty)
          IconButton(
            tooltip: 'Copy shop link',
            icon: const Icon(Icons.link_rounded),
            onPressed: () => _copy(url, 'Shop link copied.'),
          ),
      ],
    );
  }

  Widget _sendClues(Map g) {
    final p = UphaarPalette.of(context);
    final sent = (g['cluesSent'] as List).cast<Map>();
    final left = g['cluesLeft'] as int? ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Send a ${_t.clue}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Anonymous, signed with your codename. $left left.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        for (final c in sent)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: UphaarSurfaceCard(
              color: p.surfaceTint,
              borderColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.check_rounded, size: 18, color: p.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(c['text'] as String)),
                ],
              ),
            ),
          ),
        if (left > 0) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final prompt in _t.prompts)
                ActionChip(
                  label: Text(prompt),
                  onPressed: () => setState(() => _clue.text = prompt),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _clue,
            maxLength: 140,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Your ${_t.clue}',
              hintText: 'Something fun that does not give you away',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final text = _clue.text.trim();
                    if (text.length < 2) return;
                    final ok = await _act('clues', {
                      'text': text,
                    }, done: 'Sent. Sneaky!');
                    if (ok) _clue.clear();
                  },
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text('Send ${_t.clue}'),
          ),
        ],
      ],
    );
  }

  Widget _cluesReceived(Map s) {
    final p = UphaarPalette.of(context);
    final clues = (s['clues'] as List).cast<Map>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${_cap(_t.clues)} from your ${_t.giver}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Signed ${s['codename']}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (clues.isEmpty)
          UphaarSurfaceCard(
            color: p.surfaceTint,
            borderColor: Colors.transparent,
            child: Row(
              children: [
                Icon(Icons.hourglass_empty_rounded, color: p.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nothing yet. Your ${_t.giver} is thinking…',
                    style: TextStyle(color: p.muted),
                  ),
                ),
              ],
            ),
          )
        else
          for (final c in clues)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: UphaarSurfaceCard(
                color: p.primarySoft,
                borderColor: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c['text'] as String,
                      style: const TextStyle(height: 1.45),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '— ${s['codename']}',
                      style: TextStyle(
                        color: p.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _guessBox(Map s, List<Map> members) {
    final p = UphaarPalette.of(context);
    final guess = s['guess'] as Map?;
    final others = members
        .where((m) => m['isMe'] != true && m['status'] == 'JOINED')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Guess your ${_t.giver}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'You get one guess. The answer is revealed on ${_t.reveal}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (guess != null)
          UphaarSurfaceCard(
            color: p.sage,
            borderColor: Colors.transparent,
            child: Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: p.onSage),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'You guessed ${guess['displayName']}. We will see on ${_t.reveal}!',
                    style: TextStyle(color: p.onSage),
                  ),
                ),
              ],
            ),
          )
        else if (s['canGuess'] == true) ...[
          DropdownButtonFormField<String>(
            initialValue: _guessHandle,
            decoration: const InputDecoration(labelText: 'I think it is…'),
            items: [
              for (final m in others)
                DropdownMenuItem(
                  value: m['handle'] as String,
                  child: Text(m['displayName'] as String),
                ),
            ],
            onChanged: (v) => setState(() => _guessHandle = v),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy || _guessHandle == null
                ? null
                : () async {
                    final ok = await _confirm(
                      'Lock in your guess?',
                      'You only get one.',
                      'Lock it in',
                    );
                    if (ok) {
                      await _act('guess', {
                        'handle': _guessHandle,
                      }, done: 'Guess locked in.');
                    }
                  },
            icon: const Icon(Icons.psychology_alt_outlined, size: 20),
            label: const Text('Lock in my guess'),
          ),
        ],
      ],
    );
  }

  // ---------- Revealed ----------

  List<Widget> _revealed(Map<String, dynamic> d) {
    final p = UphaarPalette.of(context);
    final santa = d['santa'] as Map?;
    final reveal = santa?['revealed'] as Map?;
    final giftee = d['giftee'] as Map?;
    final chain = d['chain'] as Map?;
    final pairs = ((chain?['pairs'] as List?) ?? const []).cast<Map>();
    final correct = ((chain?['correctGuessers'] as List?) ?? const [])
        .cast<Map>();
    return [
      if (reveal != null)
        UphaarSurfaceCard(
          key: const ValueKey('santa-revealed'),
          color: p.deep,
          borderColor: Colors.transparent,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              UphaarPortrait(
                name: reveal['displayName'] as String,
                size: 84,
                src: reveal['hasAvatar'] == true
                    ? '/api/users/${reveal['handle']}/avatar'
                    : '',
              ),
              const SizedBox(height: 16),
              Text(
                'YOUR SECRET SANTA WAS',
                style: TextStyle(
                  color: p.deepAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                reveal['displayName'] as String,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.onDeep,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              SantaChip(
                label: santa?['guess'] == null
                    ? 'You did not guess'
                    : reveal['correct'] == true
                    ? 'You guessed it!'
                    : 'Not who you guessed',
                icon: reveal['correct'] == true
                    ? Icons.emoji_events_outlined
                    : Icons.sentiment_satisfied_alt_rounded,
                background: p.deepAccent,
                foreground: p.deep,
              ),
            ],
          ),
        ),
      if (giftee != null) ...[
        const SizedBox(height: 14),
        UphaarSurfaceCard(
          color: p.primarySoft,
          borderColor: Colors.transparent,
          child: Row(
            children: [
              _mark(36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  giftee['guessedMe'] == true
                      ? 'You were ${giftee['displayName']}’s ${_t.giver}, and they guessed you!'
                      : 'You were ${giftee['displayName']}’s ${_t.giver}.',
                  style: const TextStyle(height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 28),
      Text('Who gave to whom', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      UphaarSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < pairs.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${(pairs[i]['santa'] as Map)['displayName']}  →  ${(pairs[i]['giftee'] as Map)['displayName']}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if ((pairs[i]['codename'] as String? ?? '')
                              .isNotEmpty)
                            Text(
                              'was ${pairs[i]['codename']}',
                              style: TextStyle(color: p.muted, fontSize: 12.5),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 20),
      UphaarSurfaceCard(
        color: p.sage,
        borderColor: Colors.transparent,
        child: Row(
          children: [
            Icon(Icons.psychology_alt_outlined, color: p.onSage),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                correct.isEmpty
                    ? '${chain?['guessesMade'] ?? 0} guessed. No one found their ${_t.giver}. Well hidden!'
                    : 'Sharp guessers: ${correct.map((c) => c['displayName']).join(', ')}.',
                style: TextStyle(color: p.onSage, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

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
            const Text("🎁", style: TextStyle(fontSize: 56)),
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
