import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/uphaar_components.dart';

/// Find people who have opted in to be found, and read their gifting notes.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _people = const [];
  bool _searching = false;
  bool _searched = false;
  String _error = '';
  int _token = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final text = value.trim();
    if (text.length < 2) {
      setState(() {
        _people = const [];
        _searched = false;
        _searching = false;
        _error = '';
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(text));
  }

  Future<void> _search(String text) async {
    final api = context.read<ApiService>();
    final mine = ++_token;
    try {
      final data = await api.getJson(
        '/api/users/search?q=${Uri.encodeQueryComponent(text)}',
      );
      if (!mounted || mine != _token) return;
      setState(() {
        _people = (data['people'] as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
        _searching = false;
        _searched = true;
        _error = '';
      });
    } catch (error) {
      if (!mounted || mine != _token) return;
      setState(() {
        _searching = false;
        _error = api.messageOf(error);
      });
    }
  }

  void _open(Map<String, dynamic> person) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProfileSheet(person: person),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('People')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
        children: [
          Text(
            'Find someone to gift',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Search by name or page name. You will see people who chose to be found.',
            style: TextStyle(color: p.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _query,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Search people',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searching
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 20),
          if (_error.isNotEmpty)
            Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error))
          else if (!_searched && !_searching)
            UphaarSurfaceCard(
              color: p.sage,
              borderColor: Colors.transparent,
              child: Row(
                children: [
                  Icon(Icons.people_alt_outlined, color: p.onSage),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Type at least two letters to start.',
                      style: TextStyle(color: p.onSage),
                    ),
                  ),
                ],
              ),
            )
          else if (_searched && _people.isEmpty)
            Text(
              'No one matches that yet.',
              style: TextStyle(color: p.muted),
            )
          else
            for (final person in _people) ...[
              _PersonTile(person: person, onTap: () => _open(person)),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.onTap});

  final Map<String, dynamic> person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final name = person['displayName'] as String? ?? '';
    final handle = person['handle'] as String? ?? '';
    final city = person['city'] as String? ?? '';
    return UphaarSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          UphaarPortrait(
            name: name,
            size: 48,
            src: person['hasAvatar'] == true ? '/api/users/$handle/avatar' : '',
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  city.isEmpty ? '/u/$handle' : '$city · /u/$handle',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet({required this.person});

  final Map<String, dynamic> person;

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _wishes = const [];
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiService>();
    try {
      final handle = widget.person['handle'] as String;
      final data = await api.getJson('/api/users/$handle');
      if (!mounted) return;
      setState(() {
        _profile = Map<String, dynamic>.from(data['profile'] as Map);
        _wishes = (data['wishes'] as List)
            .map((w) => Map<String, dynamic>.from(w as Map))
            .toList();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = api.messageOf(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final name = widget.person['displayName'] as String? ?? '';
    final handle = widget.person['handle'] as String? ?? '';
    final profile = _profile;
    Widget fact(String label, String value) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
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
            Text(value, style: const TextStyle(height: 1.45)),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UphaarPortrait(
                name: name,
                size: 64,
                src: widget.person['hasAvatar'] == true
                    ? '/api/users/$handle/avatar'
                    : '',
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text('/u/$handle', style: TextStyle(color: p.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_error.isNotEmpty)
            Text(_error)
          else if (profile == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            fact('About', profile['bio'] as String? ?? ''),
            fact('Likes', profile['likes'] as String? ?? ''),
            fact('Please don’t get', profile['dislikes'] as String? ?? ''),
            fact('Sizes', profile['sizes'] as String? ?? ''),
            fact('A good gift', profile['giftNote'] as String? ?? ''),
            if (_wishes.isNotEmpty) ...[
              Text(
                'ON THEIR SHELF',
                style: TextStyle(
                  color: p.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              for (final wish in _wishes.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: UphaarSurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            wish['title'] as String? ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (wish['status'] == 'SELECTED')
                          Text('Taken', style: TextStyle(color: p.muted)),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
