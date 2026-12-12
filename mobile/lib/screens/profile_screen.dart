import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../format.dart';
import '../providers/auth_provider.dart';
import '../providers/festival_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/uphaar_components.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _tab = 0; // 0 = Page & Shelf, 1 = Edit Profile, 2 = Theme & Account
  late final TextEditingController _name;
  late final TextEditingController _bio;
  late final TextEditingController _city;
  late final TextEditingController _likes;
  late final TextEditingController _dislikes;
  late final TextEditingController _sizes;
  late final TextEditingController _giftNote;

  int? _birthdayMonth;
  int? _birthdayDay;
  bool _listed = false;
  bool _saving = false;
  bool _loadingShelf = true;
  bool _authBusy = false;
  String _message = '';
  String _shelfError = '';
  List<Map<String, dynamic>> _wishes = const [];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user ?? {};
    _name = TextEditingController(text: user['displayName'] as String? ?? '');
    _bio = TextEditingController(text: user['bio'] as String? ?? '');
    _city = TextEditingController(text: user['city'] as String? ?? '');
    _likes = TextEditingController(text: user['likes'] as String? ?? '');
    _dislikes = TextEditingController(text: user['dislikes'] as String? ?? '');
    _sizes = TextEditingController(text: user['sizes'] as String? ?? '');
    _giftNote = TextEditingController(text: user['giftNote'] as String? ?? '');
    _birthdayMonth = user['birthdayMonth'] as int?;
    _birthdayDay = user['birthdayDay'] as int?;
    _listed = user['listed'] == true;
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _city.dispose();
    _likes.dispose();
    _dislikes.dispose();
    _sizes.dispose();
    _giftNote.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final auth = context.read<AuthProvider>();
    if (!auth.signedIn) {
      if (mounted) setState(() => _loadingShelf = false);
      return;
    }
    try {
      final data = await context.read<ApiService>().getJson('/api/users/me');
      if (!mounted) return;
      final freshUser = data['user'];
      if (freshUser is Map) {
        final map = Map<String, dynamic>.from(freshUser);
        auth.applyUser(map);
        _syncControllers(map);
      }
      final rawWishes = data['wishes'];
      if (rawWishes is List && mounted) {
        setState(() {
          _wishes = rawWishes
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList();
          _shelfError = '';
          _loadingShelf = false;
        });
      } else if (mounted) {
        setState(() => _loadingShelf = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingShelf = false;
        _shelfError = context.read<ApiService>().messageOf(error);
      });
    }
  }

  void _syncControllers(Map<String, dynamic> user) {
    _name.text = user['displayName'] as String? ?? _name.text;
    _bio.text = user['bio'] as String? ?? '';
    _city.text = user['city'] as String? ?? '';
    _likes.text = user['likes'] as String? ?? '';
    _dislikes.text = user['dislikes'] as String? ?? '';
    _sizes.text = user['sizes'] as String? ?? '';
    _giftNote.text = user['giftNote'] as String? ?? '';
    _birthdayMonth = user['birthdayMonth'] as int?;
    _birthdayDay = user['birthdayDay'] as int?;
    _listed = user['listed'] == true;
  }

  String _birthdayText() {
    final m = _birthdayMonth;
    final d = _birthdayDay;
    if (d == null || m == null || m < 1 || m > 12) return '';
    return '$d ${_months[m - 1]}';
  }

  Future<void> _saveProfile() async {
    setState(() {
      _saving = true;
      _message = '';
    });
    try {
      final api = context.read<ApiService>();
      final response = await api.dio.patch(
        '/api/users/me',
        data: {
          'displayName': _name.text.trim(),
          'bio': _bio.text.trim(),
          'likes': _likes.text.trim(),
          'dislikes': _dislikes.text.trim(),
          'sizes': _sizes.text.trim(),
          'city': _city.text.trim(),
          'giftNote': _giftNote.text.trim(),
          'birthdayDay': _birthdayDay,
          'birthdayMonth': _birthdayMonth,
          'listed': _listed,
        },
      );
      if (response.data is Map && (response.data as Map)['user'] is Map) {
        final updated = Map<String, dynamic>.from(
          (response.data as Map)['user'] as Map,
        );
        if (mounted) context.read<AuthProvider>().applyUser(updated);
      }
      if (!mounted) return;
      setState(() => _message = 'Saved. Friends can read this on your page.');
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = context.read<ApiService>().messageOf(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyPageLink(String handle) async {
    final root = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    final url = '$root/u/$handle';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Copied $url')));
  }

  Future<void> _removeWish(String id) async {
    try {
      await context.read<ApiService>().dio.delete('/api/users/me/wishes/$id');
      if (!mounted) return;
      setState(() {
        _wishes = _wishes.where((w) => w['id'] != id).toList();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Removed from your shelf.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.read<ApiService>().messageOf(error))),
      );
    }
  }

  Future<void> _openAddWishSheet() async {
    final added = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _AddWishSheet(),
    );
    if (added == null || !mounted) return;
    setState(() {
      _wishes = [added, ..._wishes];
      _shelfError = '';
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Added to your shelf.')));
  }

  String _wishImageSrc(Map<String, dynamic> wish) {
    final imageType = wish['imageType'] as String? ?? '';
    if (imageType.isNotEmpty) return '/api/items/${wish['id']}/image';
    return wish['imageUrl'] as String? ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final p = UphaarPalette.of(context);

    if (user == null) {
      return Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/login'),
            child: const Text('Sign in'),
          ),
        ),
      );
    }

    final displayName = user['displayName'] as String? ?? 'Your page';
    final handle = user['handle'] as String? ?? '';
    final hasAvatar = user['hasAvatar'] == true;
    final metaLine = [
      if (_city.text.trim().isNotEmpty) _city.text.trim(),
      if (_birthdayText().isNotEmpty) _birthdayText(),
    ].join(' · ');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your page'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => auth.logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            _ProfileHeroCard(
              displayName: displayName,
              handle: handle,
              hasAvatar: hasAvatar,
              metaLine: metaLine,
              bio: _bio.text.trim(),
              wishCount: _wishes.length,
              listed: _listed,
              onCopyLink: handle.isEmpty ? null : () => _copyPageLink(handle),
            ),
            const SizedBox(height: 16),
            _SegmentedTabs(
              selected: _tab,
              labels: const ['Page & Shelf', 'Edit Profile', 'Theme & Account'],
              onSelected: (next) => setState(() => _tab = next),
            ),
            const SizedBox(height: 20),
            if (_tab == 0)
              _buildPageAndShelfTab(context, p)
            else if (_tab == 1)
              _buildEditProfileTab(context, p)
            else
              _buildThemeAndAccountTab(context, auth, user, p),
          ],
        ),
      ),
    );
  }

  Widget _buildPageAndShelfTab(BuildContext context, UphaarPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UphaarSectionLabel(
          kicker: 'What friends see',
          title: 'Notes for gifting',
          trailing: TextButton.icon(
            onPressed: () => setState(() => _tab = 1),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
          ),
        ),
        const SizedBox(height: 12),
        UphaarSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FactRow(
                icon: Icons.favorite_border_rounded,
                label: 'Likes',
                value: _likes.text.trim(),
                emptyText:
                    'Nothing listed yet — add coffee, books, or hobbies.',
              ),
              const Divider(height: 24),
              _FactRow(
                icon: Icons.block_rounded,
                label: 'Please don’t get me',
                value: _dislikes.text.trim(),
                emptyText: 'No skips yet.',
              ),
              if (_sizes.text.trim().isNotEmpty) ...[
                const Divider(height: 24),
                _FactRow(
                  icon: Icons.straighten_rounded,
                  label: 'Sizes',
                  value: _sizes.text.trim(),
                  emptyText: '',
                ),
              ],
              if (_giftNote.text.trim().isNotEmpty) ...[
                const Divider(height: 24),
                _FactRow(
                  icon: Icons.auto_awesome_outlined,
                  label: 'What a good gift looks like',
                  value: _giftNote.text.trim(),
                  emptyText: '',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 26),
        UphaarSectionLabel(
          kicker: 'On your shelf',
          title: 'Things I’d love',
          subtitle: 'Not a list for one occasion. When a friend picks something up, it shows as taken — and you do not see who.',
          trailing: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: _openAddWishSheet,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add wish'),
          ),
        ),
        const SizedBox(height: 14),
        if (_loadingShelf)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_shelfError.isNotEmpty && _wishes.isEmpty)
          UphaarSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Could not load your shelf',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(_shelfError, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _loadProfile,
                  child: const Text('Try again'),
                ),
              ],
            ),
          )
        else if (_wishes.isEmpty)
          UphaarSurfaceCard(
            color: p.surfaceTint.withValues(alpha: 0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.bookmarks_outlined, color: p.primary, size: 26),
                const SizedBox(height: 10),
                const Text(
                  'Your shelf is empty',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
                ),
                const SizedBox(height: 4),
                Text(
                  'Paste a Blinkit, Amazon, Flipkart, or Zepto link to keep things you would love right on your page.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _openAddWishSheet,
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('Add from a shop link'),
                ),
              ],
            ),
          )
        else
          for (final wish in _wishes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ShelfWishCard(
                wish: wish,
                imageSrc: _wishImageSrc(wish),
                onRemove: () => _removeWish(wish['id'] as String),
              ),
            ),
      ],
    );
  }

  Widget _buildEditProfileTab(BuildContext context, UphaarPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FestivalSettings(),
        const UphaarSectionLabel(
          kicker: 'Edit your page',
          title: 'What friends should know',
          subtitle: 'This is your standing page, even before any occasion list exists.',
        ),
        const SizedBox(height: 16),
        UphaarSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _city,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'City',
                  hintText: 'Pune',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _birthdayMonth,
                      decoration: const InputDecoration(
                        labelText: 'Birthday month',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Skip'),
                        ),
                        for (var i = 0; i < _months.length; i++)
                          DropdownMenuItem<int?>(
                            value: i + 1,
                            child: Text(_months[i]),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        _birthdayMonth = value;
                        if (value == null) _birthdayDay = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _birthdayDay,
                      decoration: const InputDecoration(labelText: 'Day'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Skip'),
                        ),
                        for (var d = 1; d <= 31; d++)
                          DropdownMenuItem<int?>(value: d, child: Text('$d')),
                      ],
                      onChanged: (value) => setState(() {
                        _birthdayDay = value;
                        if (value == null) _birthdayMonth = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Month and day only. The year stays off your page.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _bio,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'A little about you',
                  hintText: 'I cook on Sundays and read on the train.',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _likes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Likes',
                  hintText: 'Black coffee, linen, paper books',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _dislikes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Please don’t get me',
                  hintText: 'Mugs, scented candles, anything with a logo',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _sizes,
                decoration: const InputDecoration(
                  labelText: 'Sizes',
                  hintText: 'Shirt M, shoes 8',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _giftNote,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'What a good gift looks like',
                  hintText: 'Something I would use this month.',
                ),
              ),
              const SizedBox(height: 14),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Show my page in People discovery',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  'Friends on shared lists can see your page either way.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: _listed,
                onChanged: (v) => setState(() => _listed = v),
              ),
            ],
          ),
        ),
        if (_message.isNotEmpty) ...[
          const SizedBox(height: 12),
          UphaarSurfaceCard(
            color: p.sage,
            borderColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(_message, style: TextStyle(color: p.onSage)),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _saveProfile,
          icon: _saving
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.onPrimary,
                  ),
                )
              : const Icon(Icons.check_rounded),
          label: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }

  Widget _buildThemeAndAccountTab(
    BuildContext context,
    AuthProvider auth,
    Map<String, dynamic> user,
    UphaarPalette p,
  ) {
    final email = user['email'] as String? ?? '';
    final hasPassword = user['hasPassword'] == true;
    final googleLinked = user['googleLinked'] == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UphaarSectionLabel(
          kicker: 'Brand & theme',
          title: 'Choose your look',
          subtitle:
              'Pick a logo and palette. Light and dark follow your phone.',
        ),
        const SizedBox(height: 12),
        const UphaarThemeSwitcher(),
        const SizedBox(height: 20),
        const UphaarSectionLabel(kicker: 'Account', title: 'How you sign in'),
        const SizedBox(height: 12),
        UphaarSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.alternate_email_rounded,
                    color: p.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email.isEmpty ? 'No email set' : email,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          hasPassword
                              ? 'A password is set for this email.'
                              : 'No password yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (googleLinked)
                OutlinedButton.icon(
                  onPressed: (!_authBusy && hasPassword)
                      ? () async {
                          setState(() => _authBusy = true);
                          try {
                            await auth.unlinkGoogle();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Google was removed.'),
                                ),
                              );
                            }
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.read<ApiService>().messageOf(error),
                                  ),
                                ),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setState(() => _authBusy = false);
                            }
                          }
                        }
                      : null,
                  icon: const Icon(Icons.link_off_rounded),
                  label: Text(
                    hasPassword ? 'Remove Google' : 'Google is linked',
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: _authBusy
                      ? null
                      : () async {
                          setState(() => _authBusy = true);
                          try {
                            await auth.linkGoogle();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Google is linked.'),
                                ),
                              );
                            }
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.read<ApiService>().messageOf(error),
                                  ),
                                ),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setState(() => _authBusy = false);
                            }
                          }
                        },
                  icon: const Icon(Icons.account_circle_outlined),
                  label: const Text('Link Google'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            await auth.logout();
            if (context.mounted) context.go('/');
          },
          icon: Icon(Icons.logout_rounded, color: p.primary),
          label: Text('Sign out', style: TextStyle(color: p.primary)),
        ),
      ],
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.displayName,
    required this.handle,
    required this.hasAvatar,
    required this.metaLine,
    required this.bio,
    required this.wishCount,
    required this.listed,
    this.onCopyLink,
  });

  final String displayName;
  final String handle;
  final bool hasAvatar;
  final String metaLine;
  final String bio;
  final int wishCount;
  final bool listed;
  final VoidCallback? onCopyLink;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UphaarPortrait(
                name: displayName,
                src: hasAvatar && handle.isNotEmpty
                    ? '/api/users/$handle/avatar'
                    : '',
                size: 76,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (metaLine.isNotEmpty) ...[
                      Text(
                        metaLine.toUpperCase(),
                        style: TextStyle(
                          color: p.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      displayName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (handle.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: p.surfaceTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '/u/$handle',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        Text(
                          '$wishCount wish${wishCount == 1 ? '' : 'es'} · '
                          '${listed ? 'Discoverable' : 'Link only'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(bio, style: Theme.of(context).textTheme.bodyLarge),
          ],
          if (onCopyLink != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onCopyLink,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copy page link'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.selected,
    required this.labels,
    required this.onSelected,
  });

  final int selected;
  final List<String> labels;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected == i ? p.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: selected == i
                        ? [
                            BoxShadow(
                              color: UphaarPalette.of(context).ink
                                  .withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected == i ? p.ink : p.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.emptyText,
  });

  final IconData icon;
  final String label;
  final String value;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final hasValue = value.isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: p.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: p.muted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hasValue ? value : emptyText,
                style: TextStyle(
                  color: hasValue ? p.ink : p.muted,
                  fontSize: 14.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShelfWishCard extends StatelessWidget {
  const _ShelfWishCard({
    required this.wish,
    required this.imageSrc,
    required this.onRemove,
  });

  final Map<String, dynamic> wish;
  final String imageSrc;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final status = wish['status'] as String? ?? 'OPEN';
    final taken =
        status == 'CLAIMED' || status == 'SELECTED' || status == 'PURCHASED';
    final merchant = wish['merchant'] as String? ?? '';
    final note = wish['note'] as String? ?? '';
    final amountPaise = (wish['amountPaise'] as num?) ?? 0;

    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UphaarProductImage(src: imageSrc, size: 68),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wish['title'] as String? ?? 'Wish',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${inr(amountPaise)}${merchant.isNotEmpty ? ' · $merchant' : ''}',
                  style: TextStyle(
                    color: p.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(note, style: Theme.of(context).textTheme.bodySmall),
                ],
                if (taken) ...[
                  const SizedBox(height: 8),
                  const UphaarStatusStamp(label: 'Taken'),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: Icon(Icons.delete_outline_rounded, color: p.muted, size: 20),
          ),
        ],
      ),
    );
  }
}

class _AddWishSheet extends StatefulWidget {
  const _AddWishSheet();

  @override
  State<_AddWishSheet> createState() => _AddWishSheetState();
}

class _AddWishSheetState extends State<_AddWishSheet> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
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
      final result = await context.read<ApiService>().postJson(
        '/api/users/me/wishes',
        {
          'title': title,
          'amountRupees': rupees,
          'note': _note.text.trim(),
          'url': _url.text.trim(),
          'imageUrl': _imageUrl,
          'merchant': _merchant,
        },
      );
      final wish = result['wish'];
      if (!mounted) return;
      Navigator.of(context)
          .pop(wish is Map ? Map<String, dynamic>.from(wish) : null);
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
              'Add to your shelf',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Paste a shop link from Blinkit, Flipkart, Amazon, or Zepto — or enter the product yourself.',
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
                        labelText: 'Shop link',
                        hintText: 'https://…',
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
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note, optional',
                hintText: 'The matte black one, size M',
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
              child: Text(_saving ? 'Adding…' : 'Add to my shelf'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Festival look on or off, plus (debug builds only) a preview of any festival or the Event Planner.
class _FestivalSettings extends StatelessWidget {
  const _FestivalSettings();

  @override
  Widget build(BuildContext context) {
    final fp = context.watch<FestivalProvider>();
    final active = fp.active;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            key: const ValueKey('festival-look'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              active == null
                  ? 'Dress the app for festivals'
                  : '${active.emoji} Dress the app for ${active.name}',
            ),
            subtitle: const Text(
              'Colours, the centre button and a little sparkle follow the season. Turn off for the classic look.',
            ),
            value: fp.useFestivalLook,
            onChanged: fp.setUseFestivalLook,
          ),
          if (fp.devTools) ...[
            const SizedBox(height: 8),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Developer: preview a festival',
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey('dev-festival'),
                  isDense: true,
                  isExpanded: true,
                  value: fp.devOverride ?? 'auto',
                  items: [
                    const DropdownMenuItem(
                      value: 'auto',
                      child: Text('Automatic (by date)'),
                    ),
                    const DropdownMenuItem(
                      value: 'none',
                      child: Text('📅 Event Planner (no festival)'),
                    ),
                    for (final f in fp.registry.festivals)
                      DropdownMenuItem(
                        value: f.id,
                        child: Text('${f.emoji} ${f.name}'),
                      ),
                  ],
                  onChanged: (v) =>
                      fp.setDevOverride(v == null || v == 'auto' ? null : v),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
