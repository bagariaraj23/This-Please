import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/uphaar_theme.dart';

class ThemeProvider extends ChangeNotifier {
  static const _storageKey = 'uphaar_brand_preset';

  UphaarBrandPreset _preset = UphaarBrandPreset.editorial;
  bool _loaded = false;

  UphaarBrandPreset get preset => _preset;
  UphaarPalette get palette => UphaarPalette.forPreset(_preset);
  bool get loaded => _loaded;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final match = UphaarBrandPreset.values.where((v) => v.name == raw);
        if (match.isNotEmpty) {
          _preset = match.first;
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Could not load the saved theme preference: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> setPreset(UphaarBrandPreset next) async {
    if (_preset == next) return;
    _preset = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_storageKey, next.name);
    if (!saved) throw StateError('The theme preference could not be saved.');
  }
}
