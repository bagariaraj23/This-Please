import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import '../widgets/santa_logo.dart';

class SantaCreateScreen extends StatefulWidget {
  const SantaCreateScreen({super.key});

  @override
  State<SantaCreateScreen> createState() => _SantaCreateScreenState();
}

class _SantaCreateScreenState extends State<SantaCreateScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  final _budget = TextEditingController();
  DateTime? _date;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _budget.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final christmas = DateTime(now.year, 12, 25);
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _date ??
          (christmas.isAfter(now)
              ? christmas
              : now.add(const Duration(days: 7))),
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    if (title.length < 3) {
      setState(
        () => _error = 'Give the event a name, like “Office Santa 2026”.',
      );
      return;
    }
    final budgetText = _budget.text.trim();
    int? budget;
    if (budgetText.isNotEmpty) {
      budget = int.tryParse(budgetText);
      if (budget == null || budget < 10) {
        setState(
          () => _error = 'Budget is a whole number of rupees, at least 10.',
        );
        return;
      }
    }
    final api = context.read<ApiService>();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final data = await api.postJson('/api/santa', {
        'title': title,
        'note': _note.text.trim(),
        'budgetRupees': budget,
        'exchangeAt': _date == null ? null : _iso(_date!),
      });
      if (mounted) context.pushReplacement('/santa/${data['code']}');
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
    return Scaffold(
      appBar: AppBar(title: const Text('New Secret Santa')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
        children: [
          const Center(child: SantaLogo(size: 72)),
          const SizedBox(height: 16),
          Text(
            'Plan the exchange',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'You will get a code to share. When everyone has joined, you draw the names.',
            style: TextStyle(color: p.muted, height: 1.5),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Event name'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _budget,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Budget per gift in rupees (₹), optional',
            ),
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _pickDate,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Exchange date, optional',
                suffixIcon: _date == null
                    ? const Icon(Icons.calendar_today_outlined, size: 20)
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() => _date = null),
                      ),
              ),
              child: Text(
                _date == null ? 'Pick a day' : shortDate(_iso(_date!)),
                style: TextStyle(color: _date == null ? p.muted : p.ink),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              'On this day everyone’s Santa is revealed automatically.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'A note for everyone, optional',
              hintText: 'Bring it wrapped. No gag gifts over ₹500.',
            ),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _create,
            child: Text(_busy ? 'Creating…' : 'Create event'),
          ),
        ],
      ),
    );
  }
}
