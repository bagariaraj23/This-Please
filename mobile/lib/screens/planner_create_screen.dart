import 'dart:math';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../providers/festival_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';

/// Plan an event, or (with [code]) change one. Any type: birthday, wedding, office party, meetup, tech event.
class PlannerCreateScreen extends StatefulWidget {
  const PlannerCreateScreen({super.key, this.code});

  final String? code;

  @override
  State<PlannerCreateScreen> createState() => _PlannerCreateScreenState();
}

class _PlannerCreateScreenState extends State<PlannerCreateScreen> {
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _description = TextEditingController();
  final _capacity = TextEditingController();
  final _dressCode = TextEditingController();
  String _kind = 'OTHER';
  DateTime? _start;
  DateTime? _end;
  bool _showGuests = true;
  String _giftList = '';
  List<Map<String, dynamic>> _lists = const [];
  bool _busy = false;
  bool _loading = false;
  String _error = '';

  /// One key per form, so a double tap or a retry after a lost response makes a single event.
  final String _key =
      'k${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(1 << 30)}';

  bool get _editing => widget.code != null;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    for (final c in [_title, _venue, _description, _capacity, _dressCode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _prepare() async {
    final api = context.read<ApiService>();
    setState(() => _loading = _editing);
    try {
      final mine = await api.getJson('/api/occasions');
      _lists = [
        for (final o in mine['occasions'] as List)
          if ((o as Map)['role'] == 'ORGANIZER') Map<String, dynamic>.from(o),
      ];
      if (_editing) {
        final v = await api.getJson('/api/planner/${widget.code}');
        _title.text = v['title'] as String;
        _venue.text = v['venue'] as String? ?? '';
        _description.text = v['description'] as String? ?? '';
        _capacity.text = v['capacity'] == null ? '' : '${v['capacity']}';
        _dressCode.text = v['dressCode'] as String? ?? '';
        _kind = v['kind'] as String;
        _start = DateTime.tryParse(v['startsAt'] as String)?.toLocal();
        _end = v['endsAt'] == null
            ? null
            : DateTime.tryParse(v['endsAt'] as String)?.toLocal();
        _showGuests = v['showGuestList'] == true;
        _giftList = (v['giftList'] as Map?)?['code'] as String? ?? '';
      }
    } catch (error) {
      _error = api.messageOf(error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<DateTime?> _pick(DateTime? current) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? now.add(const Duration(days: 7)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? DateTime(2000, 1, 1, 18)),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.length < 3) {
      setState(() => _error = 'Give the event a name, like “Asha’s 30th”.');
      return;
    }
    final start = _start;
    if (start == null) {
      setState(() => _error = 'Pick when it starts.');
      return;
    }
    final capText = _capacity.text.trim();
    int? capacity;
    if (capText.isNotEmpty) {
      capacity = int.tryParse(capText);
      if (capacity == null || capacity < 1) {
        setState(() => _error = 'Capacity is a whole number of people.');
        return;
      }
    }
    final api = context.read<ApiService>();
    setState(() {
      _busy = true;
      _error = '';
    });
    final body = {
      'title': title,
      'kind': _kind,
      'startsAt': start.toUtc().toIso8601String(),
      'endsAt': _end?.toUtc().toIso8601String(),
      'venue': _venue.text.trim(),
      'description': _description.text.trim(),
      'capacity': capacity,
      'dressCode': _dressCode.text.trim(),
      'showGuestList': _showGuests,
      'giftListCode': _giftList,
    };
    try {
      if (_editing) {
        await api.dio.patch('/api/planner/${widget.code}', data: body);
        if (mounted) context.pop();
      } else {
        final result = await api.dio.post(
          '/api/planner',
          data: body,
          options: Options(headers: {'idempotency-key': _key}),
        );
        final code = (result.data as Map)['code'] as String;
        if (mounted) context.pushReplacement('/e/$code');
      }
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
    final p = UphaarPalette.of(context);
    final planner = context.watch<FestivalProvider>().registry.planner;
    final kind = planner.kind(_kind);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Change the plan' : 'Plan an event'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
              children: [
                Center(
                  child: Text(kind.emoji, style: const TextStyle(fontSize: 54)),
                ),
                const SizedBox(height: 8),
                Text(
                  kind.tagline,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted),
                ),
                const SizedBox(height: 22),
                Text(
                  'What kind of event?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in planner.kinds)
                      ChoiceChip(
                        key: ValueKey('kind-${k.id}'),
                        selected: _kind == k.id,
                        label: Text('${k.emoji} ${k.label}'),
                        onSelected: (_) => setState(() => _kind = k.id),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Event name'),
                ),
                const SizedBox(height: 16),
                _DateField(
                  key: const ValueKey('start-field'),
                  label: 'Starts',
                  value: _start,
                  onTap: () async {
                    final d = await _pick(_start);
                    if (d != null) setState(() => _start = d);
                  },
                ),
                const SizedBox(height: 16),
                _DateField(
                  label: 'Ends, optional',
                  value: _end,
                  onClear: _end == null
                      ? null
                      : () => setState(() => _end = null),
                  onTap: () async {
                    final d = await _pick(_end ?? _start);
                    if (d != null) setState(() => _end = d);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _venue,
                  decoration: const InputDecoration(
                    labelText: 'Where, optional',
                    hintText: 'Terrace, 12 MG Road, Pune',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _description,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'About the event, optional',
                    hintText: 'Bring snacks. Parking is behind the building.',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Capacity, optional',
                    helperText: 'Counts guests and their plus-ones. When full, RSVPs close.',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _dressCode,
                  decoration: const InputDecoration(
                    labelText: 'Dress code, optional',
                    hintText: 'Smart casual',
                  ),
                ),
                if (_lists.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _giftList,
                    decoration: const InputDecoration(
                      labelText: 'Attach a gift list, optional',
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('None')),
                      for (final l in _lists)
                        DropdownMenuItem(
                          value: l['code'] as String,
                          child: Text(l['title'] as String),
                        ),
                    ],
                    onChanged: (v) => setState(() => _giftList = v ?? ''),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Guests can see who is coming'),
                  subtitle: Text(
                    'Turn this off and only you see the list. Everyone still sees the totals.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: _showGuests,
                  onChanged: (v) => setState(() => _showGuests = v),
                ),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  key: const ValueKey('save-event'),
                  onPressed: _busy ? null : _save,
                  child: Text(
                    _busy
                        ? 'Saving…'
                        : (_editing ? 'Save changes' : 'Create event'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onClear == null
              ? const Icon(Icons.event_outlined, size: 20)
              : IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
        ),
        child: Text(
          value == null
              ? 'Pick a day and time'
              : formatWhen(value!.toIso8601String()),
          style: TextStyle(color: value == null ? p.muted : p.ink),
        ),
      ),
    );
  }
}
