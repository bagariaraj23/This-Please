import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../format.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/uphaar_components.dart';

const _priceBands = [
  ('UNDER_500', 'Under ₹500'),
  ('BAND_500_2K', '₹500 – ₹2,000'),
  ('BAND_2K_5K', '₹2,000 – ₹5,000'),
  ('BAND_5K_PLUS', '₹5,000 and up'),
];

const _occasionLabels = {
  'BIRTHDAY': 'Birthday',
  'WEDDING': 'Wedding',
  'FAREWELL': 'Farewell',
  'ANNIVERSARY': 'Anniversary',
  'GRADUATION': 'Graduation',
  'NEW_BABY': 'New baby',
  'HOUSEWARMING': 'Housewarming',
  'WISHLIST': 'Just a list',
  'SECRET_SANTA': 'A swap',
  'KITTY': 'A swap',
  'FUND': 'A fund',
  'TRIP_RETURN': 'A fund',
  'OTHER': 'A list',
};

class OccasionScreen extends StatefulWidget {
  const OccasionScreen({super.key, required this.code, this.claim});

  final String code;
  final String? claim;

  @override
  State<OccasionScreen> createState() => _OccasionScreenState();
}

class _OccasionScreenState extends State<OccasionScreen> {
  Map<String, dynamic>? _view;
  String _error = '';
  String _freshInvite = '';
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final claim = widget.claim;
      final path = claim == null
          ? '/api/occasions/${widget.code}'
          : '/api/occasions/${widget.code}?claim=${Uri.encodeQueryComponent(claim)}';
      final data = await context.read<ApiService>().getJson(path);
      if (!mounted) return;
      setState(() {
        _view = data;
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

  Future<void> _act(
    Future<void> Function() task, {
    String? successMessage,
  }) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await task();
      await _load();
      if (successMessage != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = context.read<ApiService>().messageOf(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
  }

  String _shareUrl() {
    final root = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    return '$root/o/${widget.code}';
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_view == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Wishlist')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: UphaarSurfaceCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.link_off_rounded, color: p.primary, size: 32),
                  const SizedBox(height: 12),
                  Text(
                    _error.isEmpty ? 'That link has gone quiet.' : _error,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () {
                      setState(() => _loading = true);
                      _load();
                    },
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final view = _view!;
    final occasion = Map<String, dynamic>.from(view['occasion'] as Map);
    final privacy = Map<String, dynamic>.from(view['privacy'] as Map);
    final pot = Map<String, dynamic>.from(view['pot'] as Map);
    final items = (view['items'] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final anonymous = occasion['potPrivacy'] == 'ANONYMOUS';
    final isHonoree = view['isHonoree'] == true;
    final isOrganizer = view['isOrganizer'] == true;
    final selfList = view['selfList'] == true;
    final open = occasion['status'] == 'OPEN';
    final signedIn = context.watch<AuthProvider>().signedIn;

    final gifts = items.where((item) => item['kind'] != 'GOAL').toList();
    final goals = items.where((item) => item['kind'] == 'GOAL').toList();
    final breakdown = view['breakdown'] as List?;
    final mine = (view['myContributions'] as List?) ?? const [];
    final linkedProfile = occasion['linkedProfile'] as Map?;

    final occasionType = occasion['occasionType'] as String? ?? 'OTHER';
    final typeLabel = _occasionLabels[occasionType] ?? 'A list';
    final eventAt = occasion['eventAt'] as String?;
    final kicker = eventAt != null && eventAt.isNotEmpty
        ? '$typeLabel · $eventAt'
        : typeLabel;
    final roleText = _roleDescription(view, occasion);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              occasion['honoreeName'] as String? ?? 'Wishlist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              typeLabel,
              style: TextStyle(
                color: p.muted,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy list link',
            onPressed: () => _copyText(_shareUrl(), 'Copied list link'),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              Text(
                kicker.toUpperCase(),
                style: TextStyle(
                  color: p.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                occasion['title'] as String? ?? 'Wishlist',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'For ${occasion['honoreeName'] ?? 'everyone'}',
                style: TextStyle(color: p.muted, fontSize: 16),
              ),
              if (linkedProfile != null) ...[
                const SizedBox(height: 14),
                UphaarSurfaceCard(
                  padding: const EdgeInsets.all(14),
                  radius: 18,
                  child: Row(
                    children: [
                      UphaarPortrait(
                        name: linkedProfile['displayName'] as String? ?? 'U',
                        src: linkedProfile['hasAvatar'] == true
                            ? '/api/users/${linkedProfile['handle']}/avatar'
                            : '',
                        size: 46,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${linkedProfile['displayName']}\'s page',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (linkedProfile['likes'] as String?)?.isNotEmpty ==
                                      true
                                  ? 'Likes ${linkedProfile['likes']}'
                                  : (linkedProfile['city'] as String?)
                                            ?.isNotEmpty ==
                                        true
                                  ? linkedProfile['city'] as String
                                  : 'Linked Uphaar profile',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if ((occasion['note'] as String?)?.isNotEmpty == true) ...[
                const SizedBox(height: 14),
                UphaarSurfaceCard(
                  color: p.surfaceTint.withValues(alpha: 0.65),
                  padding: const EdgeInsets.all(14),
                  radius: 16,
                  child: Text(
                    occasion['note'] as String,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
              if (roleText.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(roleText, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 16),
              UphaarPrivacyBanner(
                anonymous: anonymous,
                title: privacy['title'] as String? ?? '',
                body: privacy['body'] as String? ?? '',
                extra: isOrganizer && !isHonoree
                    ? privacy['organizerLine'] as String?
                    : (!isHonoree && signedIn
                          ? privacy['gifterLine'] as String?
                          : null),
              ),
              const SizedBox(height: 16),
              UphaarPotRing(
                totalPaise: ((pot['totalPaise'] as num?) ?? 0).round(),
                chipInCount: ((pot['chipInCount'] as num?) ?? 0).round(),
                targetPaise: (occasion['targetPaise'] as num?)?.round(),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (!isHonoree && open)
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () {
                              if (!signedIn) {
                                context.push('/login');
                                return;
                              }
                              _chip(occasion, goals, anonymous, privacy);
                            },
                      icon: const Icon(
                        Icons.volunteer_activism_outlined,
                        size: 18,
                      ),
                      label: const Text('Chip in'),
                    ),
                  if ((isHonoree || isOrganizer) && open)
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _openAddItemSheet(occasion),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        selfList || isHonoree
                            ? 'Add something I want'
                            : 'Add a product',
                      ),
                    ),
                  if (view['canClaimHonoree'] == true)
                    FilledButton.tonalIcon(
                      onPressed: _busy
                          ? null
                          : () => _act(
                              () => context.read<ApiService>().postJson(
                                '/api/occasions/${widget.code}/claim-honoree',
                                {'token': view['receiverClaimToken']},
                              ),
                              successMessage:
                                  'This list is now on your account.',
                            ),
                      icon: const Icon(Icons.verified_outlined, size: 18),
                      label: const Text('This list is mine'),
                    ),
                ],
              ),
              if (!open) ...[
                const SizedBox(height: 14),
                UphaarSurfaceCard(
                  color: p.surfaceTint,
                  padding: const EdgeInsets.all(14),
                  radius: 16,
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: p.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This list is closed.'
                          '${(occasion['settlementNote'] as String?)?.isNotEmpty == true ? ' ${occasion['settlementNote']}' : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 12),
                UphaarSurfaceCard(
                  color: p.primarySoft,
                  borderColor: p.primary,
                  padding: const EdgeInsets.all(12),
                  radius: 14,
                  child: Text(_error, style: TextStyle(color: p.primary)),
                ),
              ],
              const SizedBox(height: 22),
              if (items.isEmpty)
                UphaarSurfaceCard(
                  color: p.surfaceTint.withValues(alpha: 0.55),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.card_giftcard_outlined,
                        color: p.primary,
                        size: 28,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Nothing on the list yet',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selfList || isHonoree
                            ? 'Paste a shop link for something you would love to receive.'
                            : isOrganizer
                            ? 'Add a few products from any shop, or wait for them to add their own.'
                            : 'The person this is for adds what they would like here.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                )
              else ...[
                for (final (bandId, bandLabel) in _priceBands)
                  ..._buildBandSection(
                    context,
                    bandLabel,
                    gifts.where((item) => item['priceBand'] == bandId).toList(),
                    isHonoree,
                    isOrganizer,
                    signedIn,
                    open,
                  ),
                // Fallback for any gift whose priceBand doesn't match the 4 known bands
                ..._buildBandSection(
                  context,
                  'Gifts',
                  gifts
                      .where(
                        (item) =>
                            !_priceBands.any((b) => b.$1 == item['priceBand']),
                      )
                      .toList(),
                  isHonoree,
                  isOrganizer,
                  signedIn,
                  open,
                ),
              ],
              if (goals.isNotEmpty) ...[
                const SizedBox(height: 22),
                const UphaarSectionLabel(
                  kicker: 'Group gifts',
                  title: 'Give together',
                ),
                const SizedBox(height: 12),
                for (final goal in goals)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _GoalCard(
                      goal: goal,
                      canContribute: !isHonoree && open,
                      onContribute: () {
                        if (!signedIn) {
                          context.push('/login');
                          return;
                        }
                        _chip(
                          occasion,
                          goals,
                          anonymous,
                          privacy,
                          initialGoalId: goal['id'] as String?,
                        );
                      },
                    ),
                  ),
              ],
              if (breakdown != null) ...[
                const SizedBox(height: 24),
                const UphaarSectionLabel(
                  kicker: 'Only you can see this',
                  title: 'Who gave',
                ),
                const SizedBox(height: 12),
                UphaarSurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: breakdown.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Nothing in the pot yet.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < breakdown.length; i++) ...[
                              if (i > 0) const Divider(),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (breakdown[i]
                                                    as Map)['contributor']['displayName']
                                                as String,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (((breakdown[i] as Map)['note']
                                                      as String?)
                                                  ?.isNotEmpty ==
                                              true)
                                            Text(
                                              (breakdown[i] as Map)['note']
                                                  as String,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      inr(
                                        (breakdown[i] as Map)['amountPaise']
                                            as num,
                                      ),
                                      style: TextStyle(
                                        color: p.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ],
              if (isHonoree && anonymous) ...[
                const SizedBox(height: 18),
                const UphaarPrivacyBanner(
                  anonymous: true,
                  title: 'Hidden from you too',
                  body: 'This pot is anonymous. You can see the total, not who paid.',
                ),
              ],
              if (mine.isNotEmpty) ...[
                const SizedBox(height: 22),
                const UphaarSectionLabel(
                  kicker: 'Your chip-ins',
                  title: 'What you gave',
                ),
                const SizedBox(height: 10),
                UphaarSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final row in mine)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${inr((row as Map)['amountPaise'] as num)}'
                            '${(row['itemTitle'] as String?)?.isNotEmpty == true ? ' · ${row['itemTitle']}' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        anonymous
                            ? 'These stay on your screen. The receiver and organizer do not see them.'
                            : 'Other gifters cannot see this. The receiver can.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
              if (isOrganizer) ...[
                const SizedBox(height: 24),
                const UphaarSectionLabel(
                  kicker: 'Organizer tools',
                  title: 'Manage this list',
                ),
                const SizedBox(height: 12),
                if (view['invitePending'] == true)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: UphaarSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${occasion['honoreeName']} has not joined yet',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Make a new private link if they missed the first one. Once they join, signing in is enough.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          if (_freshInvite.isNotEmpty) ...[
                            SelectableText(
                              _freshInvite,
                              style: TextStyle(color: p.primary, fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => _copyText(
                                _freshInvite,
                                'Copied private invite link',
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text('Copy private link'),
                            ),
                          ] else
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      setState(() => _busy = true);
                                      try {
                                        final res = await context
                                            .read<ApiService>()
                                            .postJson(
                                              '/api/occasions/${widget.code}/invite',
                                              {},
                                            );
                                        final token =
                                            res['receiverClaimToken']
                                                as String?;
                                        if (token != null && mounted) {
                                          setState(() {
                                            _freshInvite =
                                                '${_shareUrl()}?claim=$token';
                                          });
                                        }
                                      } catch (error) {
                                        if (mounted) {
                                          setState(
                                            () => _error = context
                                                .read<ApiService>()
                                                .messageOf(error),
                                          );
                                        }
                                      } finally {
                                        if (mounted) {
                                          setState(() => _busy = false);
                                        }
                                      }
                                    },
                              icon: const Icon(
                                Icons.vpn_key_outlined,
                                size: 18,
                              ),
                              label: const Text('Make a new private link'),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (open)
                  UphaarSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Close the list',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Closing stops new gifts and new chip-ins while keeping the products visible.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: _busy ? null : _confirmSettle,
                          child: const Text('Close the list'),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBandSection(
    BuildContext context,
    String label,
    List<Map<String, dynamic>> items,
    bool isHonoree,
    bool isOrganizer,
    bool signedIn,
    bool open,
  ) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text(label, style: Theme.of(context).textTheme.titleLarge),
      ),
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _GiftCard(
            item: item,
            isHonoree: isHonoree,
            isOrganizer: isOrganizer,
            signedIn: signedIn,
            open: open,
            busy: _busy,
            onCopyLink: (url) => _copyText(url, 'Copied product link'),
            onClaim: () {
              if (!signedIn) {
                context.push('/login');
                return;
              }
              _act(
                () => context.read<ApiService>().postJson(
                  '/api/items/${item['id']}/claim',
                  {},
                ),
                successMessage:
                    'Marked as yours. Nobody else will double-buy it.',
              );
            },
            onRelease: () => _act(
              () => context.read<ApiService>().postJson(
                '/api/items/${item['id']}/release',
                {},
              ),
              successMessage: 'Put back on the list.',
            ),
          ),
        ),
      const SizedBox(height: 8),
    ];
  }

  String _roleDescription(
    Map<String, dynamic> view,
    Map<String, dynamic> occasion,
  ) {
    if (view['selfList'] == true) {
      return 'This is your list. Add what you want — you see what is taken, not who is bringing it.';
    }
    if (view['isHonoree'] == true) {
      return 'This list is yours. You see what is taken, not who is bringing it.';
    }
    if (view['isOrganizer'] == true && view['claimLinkOpen'] == true) {
      return 'This is the private link for ${occasion['honoreeName']}. Send it to them.';
    }
    if (view['isOrganizer'] == true) {
      return 'You organized this. You can see who is bringing each gift. ${occasion['honoreeName']} cannot.';
    }
    if (view['canClaimHonoree'] == true) {
      return 'This private link is for you. Confirm the list is yours to keep it on your account.';
    }
    return '';
  }

  Future<void> _confirmSettle() async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close this list?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'New gifts and chip-ins will stop. Existing items stay on the page.',
            ),
            const SizedBox(height: 18),
            TextField(
              controller: note,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Closing note, optional',
                hintText: 'Where the pot went or thank-you note',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Close list'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(
      () => context.read<ApiService>().postJson(
        '/api/occasions/${widget.code}/settle',
        {'note': note.text.trim()},
      ),
      successMessage: 'List closed.',
    );
  }

  Future<void> _openAddItemSheet(Map<String, dynamic> occasion) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddOccasionItemSheet(code: occasion['code'] as String),
    );
    if (added == true && mounted) {
      await _load();
    }
  }

  Future<void> _chip(
    Map occasion,
    List<Map<String, dynamic>> goals,
    bool anonymous,
    Map privacy, {
    String? initialGoalId,
  }) async {
    final suggested =
        ((occasion['suggestedPaise'] as List?) ?? [50000, 150000, 300000])
            .map((v) => (v as num).round())
            .toList();
    final defaultPaise = suggested.length > 1 ? suggested[1] : suggested.first;
    final amount = TextEditingController(
      text: '${(defaultPaise / 100).round()}',
    );
    final note = TextEditingController();
    String? selectedGoalId = initialGoalId;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                32 + MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Chip in',
                      style: Theme.of(sheetContext).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    UphaarPrivacyBanner(
                      anonymous: anonymous,
                      title: anonymous
                          ? 'Anonymous pot'
                          : 'Visible to the receiver',
                      body: anonymous
                          ? 'Pay whatever you like. Nobody sees that it was you.'
                          : (privacy['gifterLine'] as String? ?? ''),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final paise in suggested)
                          ActionChip(
                            label: Text(inr(paise)),
                            onPressed: () {
                              amount.text = '${(paise / 100).round()}';
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Amount in rupees (₹)',
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: note,
                      decoration: const InputDecoration(
                        labelText: 'Note, optional',
                      ),
                    ),
                    if (goals.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      DropdownButtonFormField<String?>(
                        initialValue: selectedGoalId,
                        decoration: const InputDecoration(
                          labelText: 'Put it toward',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('The shared pot'),
                          ),
                          for (final g in goals)
                            DropdownMenuItem<String?>(
                              value: g['id'] as String,
                              child: Text(g['title'] as String),
                            ),
                        ],
                        onChanged: (v) =>
                            setSheetState(() => selectedGoalId = v),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(sheetContext, true),
                      child: const Text('Pay via Razorpay'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'A chip-in stays pending until Razorpay confirms it.',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (ok != true || !mounted) return;
    final rupees = int.tryParse(amount.text.trim());
    if (rupees == null || rupees < 10) {
      setState(() => _error = 'Enter whole rupees, at least ₹10.');
      return;
    }
    final api = context.read<ApiService>();
    await _act(() async {
      final started = await api.postJson('/api/contributions', {
        'code': occasion['code'],
        'amountRupees': rupees,
        'note': note.text.trim(),
        'itemId': ?selectedGoalId,
      });
      if (started['orderId'] == null) {
        throw StateError('Payments are not connected yet.');
      }
      throw StateError(
        'Razorpay has the order. Finish checkout on the website, then pull to refresh.',
      );
    });
  }
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({
    required this.item,
    required this.isHonoree,
    required this.isOrganizer,
    required this.signedIn,
    required this.open,
    required this.busy,
    required this.onCopyLink,
    required this.onClaim,
    required this.onRelease,
  });

  final Map<String, dynamic> item;
  final bool isHonoree;
  final bool isOrganizer;
  final bool signedIn;
  final bool open;
  final bool busy;
  final ValueChanged<String> onCopyLink;
  final VoidCallback onClaim;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final selected = item['status'] == 'SELECTED';
    final you = item['youSelected'] == true;
    final claimer = item['claimer'] as Map?;
    final merchant = item['merchant'] as String? ?? '';
    final note = item['note'] as String? ?? '';
    final url = item['url'] as String? ?? '';
    final must = item['priority'] == 'MUST';
    final withinPot = item['withinPot'] == true;

    final stampLabel = you
        ? 'You are bringing this'
        : claimer != null
        ? 'Being brought by ${claimer['displayName']}'
        : 'Taken';

    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      color: selected ? p.card.withValues(alpha: 0.72) : p.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UphaarProductImage(
                src: item['imageUrl'] as String? ?? '',
                size: 72,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title'] as String? ?? 'Gift',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15.5,
                        color: selected ? p.muted : p.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${inr((item['amountPaise'] as num?) ?? 0)}'
                      '${merchant.isNotEmpty ? ' · $merchant' : ''}'
                      '${must ? ' · Must have' : ''}',
                      style: TextStyle(
                        color: p.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    if (withinPot) ...[
                      const SizedBox(height: 3),
                      Text(
                        'The pot can cover this',
                        style: TextStyle(color: p.onSage, fontSize: 12),
                      ),
                    ],
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(note, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (selected)
                Expanded(
                  child: UphaarStatusStamp(label: stampLabel, highlight: you),
                )
              else if (url.isNotEmpty)
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: () => onCopyLink(url),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.link_rounded, size: 16, color: p.muted),
                            const SizedBox(width: 5),
                            Text(
                              'Copy shop link',
                              style: TextStyle(
                                color: p.muted,
                                fontSize: 13,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (open && !isHonoree) ...[
                if (selected)
                  if (you || isOrganizer)
                    TextButton(
                      onPressed: busy ? null : onRelease,
                      child: const Text('Put back'),
                    )
                  else
                    const SizedBox.shrink()
                else
                  OutlinedButton(
                    onPressed: busy ? null : onClaim,
                    child: const Text("I'll take this"),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.canContribute,
    required this.onContribute,
  });

  final Map<String, dynamic> goal;
  final bool canContribute;
  final VoidCallback onContribute;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final funded = (goal['fundedPaise'] as num?) ?? 0;
    final total = (goal['amountPaise'] as num?) ?? 0;
    final ratio = total > 0 ? (funded / total).clamp(0.0, 1.0) : 0.0;

    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  goal['title'] as String? ?? 'Group gift',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                  ),
                ),
              ),
              if (canContribute)
                OutlinedButton(
                  onPressed: onContribute,
                  child: const Text('Add to this'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio.toDouble(),
              minHeight: 7,
              color: p.primary,
              backgroundColor: p.surfaceTint,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${inr(funded)} of ${inr(total)} earmarked',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AddOccasionItemSheet extends StatefulWidget {
  const _AddOccasionItemSheet({required this.code});

  final String code;

  @override
  State<_AddOccasionItemSheet> createState() => _AddOccasionItemSheetState();
}

class _AddOccasionItemSheetState extends State<_AddOccasionItemSheet> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'EXCLUSIVE';
  String _imageUrl = '';
  String _merchant = '';
  bool _pulling = false;
  bool _saving = false;
  String _pullNote = '';
  String _error = '';

  @override
  void dispose() {
    _url.dispose();
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _fetchLink() async {
    final link = _url.text.trim();
    if (link.isEmpty) return;
    setState(() {
      _pulling = true;
      _pullNote = '';
      _error = '';
    });
    try {
      final product = await context.read<ApiService>().postJson('/api/unfurl', {
        'url': link,
      });
      if (!mounted) return;
      setState(() {
        final t = product['title'] as String? ?? '';
        final u = product['url'] as String? ?? '';
        final img = product['imageUrl'] as String? ?? '';
        final m = product['merchant'] as String? ?? '';
        final rupees = product['amountRupees'];
        if (t.isNotEmpty) _title.text = t;
        if (u.isNotEmpty) _url.text = u;
        if (img.isNotEmpty) _imageUrl = img;
        if (m.isNotEmpty) _merchant = m;
        if (rupees is num) _amount.text = '${rupees.round()}';
        _pullNote =
            (product['detail'] as String?) ??
            (img.isNotEmpty
                ? 'Filled in from the link.'
                : rupees != null
                ? 'Got the name and price.'
                : 'Got the name. Enter the price in rupees.');
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _pullNote = context.read<ApiService>().messageOf(error));
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    final rupees = int.tryParse(_amount.text.trim());
    if (title.length < 2) {
      setState(() => _error = 'Add a name for the wish.');
      return;
    }
    if (rupees == null || rupees < 1) {
      setState(() => _error = 'Add the price in whole rupees.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await context.read<ApiService>().postJson(
        '/api/occasions/${widget.code}/items',
        {
          'title': title,
          'amountRupees': rupees,
          'note': _note.text.trim(),
          'url': _url.text.trim(),
          'imageUrl': _imageUrl,
          'merchant': _merchant,
          'kind': _kind,
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = context.read<ApiService>().messageOf(error));
    } finally {
      if (mounted) setState(() => _saving = false);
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add a product',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Paste a shop link to fill in the name, photo, and price. Claims reserve the gift; purchase happens on the shop.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _url,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Product link',
                        hintText: 'Blinkit, Flipkart, Amazon, Zepto…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _pulling ? null : _fetchLink,
                    child: Text(_pulling ? 'Reading…' : 'Fetch'),
                  ),
                ],
              ),
            ),
            if (_pullNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_pullNote, style: Theme.of(context).textTheme.bodySmall),
            ],
            if (_imageUrl.isNotEmpty || _title.text.isNotEmpty) ...[
              const SizedBox(height: 12),
              UphaarSurfaceCard(
                padding: const EdgeInsets.all(12),
                radius: 16,
                child: Row(
                  children: [
                    UphaarProductImage(src: _imageUrl, size: 52, radius: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title.text.isEmpty
                                ? 'Product preview'
                                : _title.text,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_merchant.isNotEmpty)
                            Text(
                              _merchant,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Price in rupees (₹)',
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  selected: _kind == 'EXCLUSIVE',
                  label: const Text('One person claims it'),
                  onSelected: (_) => setState(() => _kind = 'EXCLUSIVE'),
                ),
                ChoiceChip(
                  selected: _kind == 'GOAL',
                  label: const Text('Group fund'),
                  onSelected: (_) => setState(() => _kind = 'GOAL'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note, optional',
                hintText: 'Size, colour, or a note',
              ),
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
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Adding…' : 'Add to the list'),
            ),
          ],
        ),
      ),
    );
  }
}
