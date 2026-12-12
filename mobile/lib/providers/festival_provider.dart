import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../festival/festival.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';

/// Which festival the app is dressed for, and the choices around it.
///
/// Who decides, strongest first:
///  1. a developer's preview (debug builds only),
///  2. the server (`GET /api/festival`), so every device agrees and an operator can override it,
///  3. the calendar in the bundled registry, if the server cannot be reached.
/// So the centre button never goes missing, even offline.
class FestivalProvider extends ChangeNotifier {
  FestivalProvider(
    this.registry, {
    DateTime Function()? clock,
    this.devTools = kDebugMode,
  }) : _clock = clock ?? DateTime.now;

  static const _lookKey = 'uphaar_festival_look';
  static const _devKey = 'uphaar_dev_festival';

  final FestivalRegistry registry;
  final DateTime Function() _clock;

  /// Debug builds (or --dart-define=DEV_TOOLS=true) get a festival picker. Release builds never do.
  final bool devTools;

  bool _useFestivalLook = true;
  String? _devOverride;
  String? _serverId;
  bool _serverKnown = false;

  Festival? get _calendar => registry.active(todayInIndia(_clock()));

  /// The festival in season, or null: then the Event Planner is front and centre.
  Festival? get active {
    final dev = _devOverride;
    if (devTools && dev != null) {
      return dev == 'none' ? null : registry.byId(dev);
    }
    if (_serverKnown) {
      final fromServer = registry.byId(_serverId);
      // A server newer than this app may name a festival we do not know. Fall back to the calendar then.
      if (_serverId == null || fromServer != null) return fromServer;
    }
    return _calendar;
  }

  String get source {
    if (devTools && _devOverride != null) return 'dev';
    return _serverKnown ? 'server' : 'calendar';
  }

  bool get useFestivalLook => _useFestivalLook;

  /// True when the app is dressed for a festival right now.
  bool get festive => _useFestivalLook && active != null;

  String? get devOverride => _devOverride;

  /// The festival's palette, or null when the app is using its base look.
  UphaarPalette? palette(Brightness brightness) =>
      festive ? active!.palette(brightness) : null;

  /// The word on the centre of the bottom bar.
  String get centreLabel => active?.copy.tab ?? registry.planner.tab;

  Future<void> load(ApiService? api) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _useFestivalLook = prefs.getBool(_lookKey) ?? true;
      _devOverride = devTools ? prefs.getString(_devKey) : null;
    } catch (_) {}
    notifyListeners();
    if (api != null) await refresh(api);
  }

  /// Asks the server. A failure is fine: the calendar already answered.
  Future<void> refresh(ApiService api) async {
    try {
      final data = await api
          .getJson('/api/festival')
          .timeout(const Duration(seconds: 4));
      final active = data['active'];
      _serverId = active is Map ? active['id'] as String? : null;
      _serverKnown = true;
      notifyListeners();
    } catch (_) {
      // Keep whatever we had.
    }
  }

  Future<void> setUseFestivalLook(bool value) async {
    if (_useFestivalLook == value) return;
    _useFestivalLook = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lookKey, value);
  }

  /// Developer preview. `none` shows the Event Planner, an id shows that festival, null goes back to automatic.
  Future<void> setDevOverride(String? value) async {
    if (!devTools || _devOverride == value) return;
    _devOverride = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_devKey);
    } else {
      await prefs.setString(_devKey, value);
    }
  }
}
