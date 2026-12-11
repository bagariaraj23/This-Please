import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key, this.forMe = false});

  final bool forMe;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  final _title = TextEditingController();
  final _who = TextEditingController();
  final _email = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'GIFTS';
  late String _celebration;
  String _privacy = 'NAMED';
  late bool _self;
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _self = widget.forMe;
    _celebration = widget.forMe ? 'WISHLIST' : 'BIRTHDAY';
  }

  @override
  void dispose() {
    _title.dispose();
    _who.dispose();
    _email.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New list')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
        children: [
          Text(
            'What are people giving?',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          const Text(
            'A product list, a swap, or a fund. Paste shop links after the list exists.',
          ),
          const SizedBox(height: 20),
          _KindTile(
            selected: _kind == 'GIFTS',
            title: 'Gifts for someone',
            body: 'They name the products. One person claims each one.',
            onTap: () => setState(() => _kind = 'GIFTS'),
          ),
          const SizedBox(height: 10),
          _KindTile(
            selected: _kind == 'SWAP',
            title: 'A swap',
            body: 'Everyone brings one thing. The list shows what is taken, not who took it.',
            onTap: () => setState(() => _kind = 'SWAP'),
          ),
          const SizedBox(height: 10),
          _KindTile(
            selected: _kind == 'FUND',
            title: 'A fund',
            body: 'Money toward one goal. Products are optional.',
            onTap: () => setState(() => _kind = 'FUND'),
          ),
          const SizedBox(height: 24),
          if (_kind == 'GIFTS')
            DropdownButtonFormField(
              initialValue: _celebration,
              decoration: const InputDecoration(labelText: 'Occasion'),
              items: const [
                DropdownMenuItem(value: 'BIRTHDAY', child: Text('Birthday')),
                DropdownMenuItem(value: 'WEDDING', child: Text('Wedding')),
                DropdownMenuItem(value: 'FAREWELL', child: Text('Farewell')),
                DropdownMenuItem(
                  value: 'ANNIVERSARY',
                  child: Text('Anniversary'),
                ),
                DropdownMenuItem(
                  value: 'GRADUATION',
                  child: Text('Graduation'),
                ),
                DropdownMenuItem(value: 'NEW_BABY', child: Text('New baby')),
                DropdownMenuItem(
                  value: 'HOUSEWARMING',
                  child: Text('Housewarming'),
                ),
                DropdownMenuItem(value: 'WISHLIST', child: Text('Just a list')),
              ],
              onChanged: (value) =>
                  setState(() => _celebration = value ?? _celebration),
            ),
          if (_kind == 'GIFTS') const SizedBox(height: 16),
          TextField(
            controller: _title,
            decoration: InputDecoration(
              labelText: _kind == 'FUND'
                  ? 'What is the money for'
                  : 'Name the list',
            ),
          ),
          const SizedBox(height: 8),
          if (_kind == 'GIFTS')
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('This list is mine'),
              value: _self,
              onChanged: (value) => setState(() => _self = value),
            ),
          if (_kind != 'GIFTS' || !_self) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _who,
              decoration: InputDecoration(
                labelText: _kind == 'GIFTS'
                    ? 'Who is it for'
                    : _kind == 'FUND'
                    ? 'Who receives it'
                    : 'Group name, optional',
              ),
            ),
          ],
          if (_kind == 'GIFTS' && !_self) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Their email',
                helperText: 'Only this account can claim the list. It is not shown publicly.',
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'A line for the group',
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Who sees the money',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _PrivacyTile(
            selected: _privacy == 'NAMED',
            title: 'Visible to the receiver',
            body: 'They see who paid and how much. You and the other gifters only see the total.',
            anonymous: false,
            onTap: () => setState(() => _privacy = 'NAMED'),
          ),
          const SizedBox(height: 10),
          _PrivacyTile(
            selected: _privacy == 'ANONYMOUS',
            title: 'Anonymous pot',
            body: 'Anyone with the link can pay whatever they like. The receiver and the organizer cannot see who paid or how much.',
            anonymous: true,
            onTap: () => setState(() => _privacy = 'ANONYMOUS'),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    setState(() {
                      _busy = true;
                      _error = '';
                    });
                    final api = context.read<ApiService>();
                    try {
                      final gifts = _kind == 'GIFTS';
                      final result = await api.postJson('/api/occasions', {
                        'title': _title.text.trim(),
                        'honoreeName': gifts
                            ? (_self ? 'Me' : _who.text.trim())
                            : (_who.text.trim().isEmpty
                                  ? (_kind == 'SWAP' ? 'The group' : 'The fund')
                                  : _who.text.trim()),
                        if (gifts && !_self) 'honoreeEmail': _email.text.trim(),
                        'occasionType': gifts
                            ? _celebration
                            : (_kind == 'SWAP' ? 'SECRET_SANTA' : 'FUND'),
                        'setting': 'PERSONAL',
                        'note': _note.text,
                        'potPrivacy': _privacy,
                        'suggestedRupees': _kind == 'FUND'
                            ? [500, 1000, 2000]
                            : [500, 1500, 3000],
                        'selfHonoree': gifts && _self,
                      });
                      final token = result['receiverClaimToken'];
                      if (token is String && context.mounted) {
                        final link =
                            '${AppConfig.apiBaseUrl}/o/${result['code']}?claim=$token';
                        await showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Private receiver link'),
                            content: Text(
                              'Shown once. Send this only to the receiver.\n\n$link',
                            ),
                          ),
                        );
                      }
                      if (context.mounted) context.go('/o/${result['code']}');
                    } catch (error) {
                      if (mounted) {
                        setState(() => _error = api.messageOf(error));
                      }
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            child: const Text('Create the list'),
          ),
        ],
      ),
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile({
    required this.selected,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Material(
      color: selected ? p.sage : p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? p.onSage.withValues(alpha: 0.25) : p.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? p.onSage : p.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: TextStyle(
                  color: selected ? p.onSage.withValues(alpha: 0.85) : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacyTile extends StatelessWidget {
  const _PrivacyTile({
    required this.selected,
    required this.title,
    required this.body,
    required this.anonymous,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String body;
  final bool anonymous;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final anonymousOn = selected && anonymous;
    return Material(
      color: anonymousOn
          ? p.deep
          : selected
          ? p.sage
          : p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: anonymousOn
              ? p.deep
              : selected
              ? p.onSage.withValues(alpha: 0.25)
              : p.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: anonymousOn
                      ? p.onDeep
                      : selected
                      ? p.onSage
                      : p.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: TextStyle(
                  color: anonymousOn
                      ? p.onDeep.withValues(alpha: 0.86)
                      : selected
                      ? p.onSage.withValues(alpha: 0.86)
                      : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
