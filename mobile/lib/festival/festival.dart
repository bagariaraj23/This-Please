import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../theme/uphaar_theme.dart';

/// The festival registry the app dresses itself from. It is the same file the website and the server
/// use (festivals/festivals.json), bundled as an offline fallback. The server's answer wins when reachable.
class FestivalRegistry {
  FestivalRegistry({required this.festivals, required this.planner});

  final List<Festival> festivals;
  final PlannerInfo planner;

  static const assetPath = 'assets/festivals.json';

  static Future<FestivalRegistry> load() async =>
      FestivalRegistry.parse(await rootBundle.loadString(assetPath));

  factory FestivalRegistry.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return FestivalRegistry(
      festivals: [
        for (final f in json['festivals'] as List)
          Festival.fromJson(Map<String, dynamic>.from(f as Map)),
      ],
      planner: PlannerInfo.fromJson(
        Map<String, dynamic>.from(json['planner'] as Map),
      ),
    );
  }

  /// A registry with no festivals: the Event Planner is always the centre. Used before the real one loads.
  factory FestivalRegistry.empty() =>
      FestivalRegistry(festivals: const [], planner: PlannerInfo.fallback());

  Festival? byId(String? id) {
    for (final f in festivals) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// The festival in season on a date (YYYY-MM-DD), or null. Same rule as the server and the website.
  Festival? active(String day) => activeFestival(day, festivals);
}

class FestivalCalendar {
  const FestivalCalendar({
    required this.rule,
    required this.before,
    required this.after,
    this.month = 0,
    this.day = 0,
    this.weekday = 0,
    this.nth = 0,
    this.dates = const [],
  });

  final String rule; // fixed | nth-weekday | dates
  final int month, day, weekday, nth, before, after;
  final List<String> dates;

  factory FestivalCalendar.fromJson(Map<String, dynamic> j) => FestivalCalendar(
    rule: j['rule'] as String,
    before: j['before'] as int,
    after: j['after'] as int,
    month: (j['month'] as int?) ?? 0,
    day: (j['day'] as int?) ?? 0,
    weekday: (j['weekday'] as int?) ?? 0,
    nth: (j['nth'] as int?) ?? 0,
    dates: [for (final d in (j['dates'] as List? ?? const [])) d as String],
  );
}

class FestivalCopy {
  const FestivalCopy({
    required this.event,
    required this.tab,
    required this.hubTitle,
    required this.hubSubtitle,
    required this.start,
    required this.join,
    required this.giver,
    required this.recipient,
    required this.clue,
    required this.clues,
    required this.reveal,
    required this.giftBoxTitle,
    required this.intentLabel,
    required this.intentHint,
    required this.intentPlaceholder,
    required this.steps,
    required this.tapCaptions,
    required this.prompts,
  });

  final String event, tab, hubTitle, hubSubtitle, start, join, giver, recipient;
  final String clue, clues, reveal, giftBoxTitle;
  final String intentLabel, intentHint, intentPlaceholder;
  final List<String> steps, tapCaptions, prompts;

  factory FestivalCopy.fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => [for (final x in j[k] as List) x as String];
    String s(String k) => j[k] as String;
    return FestivalCopy(
      event: s('event'),
      tab: s('tab'),
      hubTitle: s('hubTitle'),
      hubSubtitle: s('hubSubtitle'),
      start: s('start'),
      join: s('join'),
      giver: s('giver'),
      recipient: s('recipient'),
      clue: s('clue'),
      clues: s('clues'),
      reveal: s('reveal'),
      giftBoxTitle: s('giftBoxTitle'),
      intentLabel: s('intentLabel'),
      intentHint: s('intentHint'),
      intentPlaceholder: s('intentPlaceholder'),
      steps: list('steps'),
      tapCaptions: list('tapCaptions'),
      prompts: list('prompts'),
    );
  }

  /// The original Christmas words, used when an old event or a server answer does not say.
  static FestivalCopy get christmas => const FestivalCopy(
    event: 'Secret Santa',
    tab: 'Santa',
    hubTitle: 'Draw names. Keep it secret.',
    hubSubtitle: 'Everyone gets one person to gift. Only you know who, and only your Santa sees your wishlist.',
    start: 'Start an event',
    join: 'Join with a code',
    giver: 'Santa',
    recipient: 'giftee',
    clue: 'clue',
    clues: 'clues',
    reveal: 'Reveal Day',
    giftBoxTitle: 'Your giftee is waiting',
    intentLabel: 'A note for your Santa',
    intentHint: 'Hints, sizes, or a wish. Only your Santa sees it.',
    intentPlaceholder: 'I would love a good book.',
    steps: ['Joined', 'Added a note', 'Sent a clue', 'Made a guess'],
    tapCaptions: ['Ho ho ho!', 'Santa is checking the list twice…'],
    prompts: [
      'I laughed at your joke last week',
      'We have shared a lift ride',
      'I know your coffee order',
      'Guess my favourite biscuit',
      'I am not who you think I am',
    ],
  );
}

class FestivalMechanics {
  const FestivalMechanics({
    this.intent = false,
    this.teams = false,
    this.diyas = false,
    this.countdown = false,
  });

  final bool intent, teams, diyas, countdown;

  factory FestivalMechanics.fromJson(Map<String, dynamic>? j) =>
      FestivalMechanics(
        intent: j?['intent'] == true,
        teams: j?['teams'] == true,
        diyas: j?['diyas'] == true,
        countdown: j?['countdown'] == true,
      );
}

Color _hex(String rgb) => Color(0xFF000000 | int.parse(rgb, radix: 16));

class Festival {
  Festival({
    required this.id,
    required this.name,
    required this.emoji,
    required this.mark,
    required this.effects,
    required this.mechanics,
    required this.particles,
    required this.copy,
    required this.calendar,
    required this.light,
    required this.dark,
    required this.teams,
  });

  final String id, name, emoji, mark;
  final List<String> effects, particles, teams;
  final FestivalMechanics mechanics;
  final FestivalCopy copy;
  final FestivalCalendar calendar;
  final Map<String, String> light, dark;

  /// "painter:santa" is drawn in code. Anything else is a glyph.
  bool get drawnMark => mark.startsWith('painter:');

  factory Festival.fromJson(Map<String, dynamic> j) {
    final palette = Map<String, dynamic>.from(j['palette'] as Map);
    Map<String, String> colours(String mode) => {
      for (final e in (palette[mode] as Map).entries)
        e.key as String: e.value as String,
    };
    return Festival(
      id: j['id'] as String,
      name: j['name'] as String,
      emoji: j['emoji'] as String,
      mark: j['mark'] as String,
      effects: [for (final e in j['effects'] as List) e as String],
      particles: [for (final e in j['particles'] as List) e as String],
      teams: [for (final e in (j['teams'] as List? ?? const [])) e as String],
      mechanics: FestivalMechanics.fromJson(
        j['mechanics'] == null
            ? null
            : Map<String, dynamic>.from(j['mechanics'] as Map),
      ),
      copy: FestivalCopy.fromJson(Map<String, dynamic>.from(j['copy'] as Map)),
      calendar: FestivalCalendar.fromJson(
        Map<String, dynamic>.from(j['calendar'] as Map),
      ),
      light: colours('light'),
      dark: colours('dark'),
    );
  }

  /// This festival's palette as the app's theme extension. Splash colours follow from the main ones.
  UphaarPalette palette(Brightness brightness) {
    final c = brightness == Brightness.light ? light : dark;
    Color k(String name) => _hex(c[name]!);
    final isLight = brightness == Brightness.light;
    return UphaarPalette(
      preset: UphaarBrandPreset.festive,
      name: name,
      tagline: copy.event,
      scaffold: k('scaffold'),
      card: k('card'),
      surfaceTint: k('surfaceTint'),
      border: k('border'),
      primary: k('primary'),
      onPrimary: k('onPrimary'),
      primarySoft: k('primarySoft'),
      ink: k('ink'),
      muted: k('muted'),
      deep: k('deep'),
      onDeep: k('onDeep'),
      deepAccent: k('deepAccent'),
      sage: k('sage'),
      onSage: k('onSage'),
      splashBg: isLight ? k('deep') : k('scaffold'),
      splashText: isLight ? k('onDeep') : k('ink'),
      splashMuted: k('deepAccent'),
      splashGlow: k('deepAccent').withValues(alpha: 0.2),
      festivalId: id,
      effects: effects,
    );
  }
}

class PlannerKind {
  const PlannerKind({
    required this.id,
    required this.label,
    required this.emoji,
    required this.tagline,
    required this.heroBg,
    required this.heroFg,
    required this.heroAccent,
  });

  final String id, label, emoji, tagline;
  final Color heroBg, heroFg, heroAccent;

  factory PlannerKind.fromJson(Map<String, dynamic> j) {
    final h = Map<String, dynamic>.from(j['hero'] as Map);
    Color c(String v) => _hex(v.substring(1));
    return PlannerKind(
      id: j['id'] as String,
      label: j['label'] as String,
      emoji: j['emoji'] as String,
      tagline: j['tagline'] as String,
      heroBg: c(h['bg'] as String),
      heroFg: c(h['fg'] as String),
      heroAccent: c(h['accent'] as String),
    );
  }
}

class PlannerInfo {
  const PlannerInfo({
    required this.emoji,
    required this.tab,
    required this.name,
    required this.hubTitle,
    required this.hubSubtitle,
    required this.start,
    required this.kinds,
    required this.tapCaptions,
  });

  final String emoji, tab, name, hubTitle, hubSubtitle, start;
  final List<PlannerKind> kinds;
  final List<String> tapCaptions;

  factory PlannerInfo.fromJson(Map<String, dynamic> j) => PlannerInfo(
    emoji: j['emoji'] as String,
    tab: j['tab'] as String,
    name: j['name'] as String,
    hubTitle: j['hubTitle'] as String,
    hubSubtitle: j['hubSubtitle'] as String,
    start: j['start'] as String,
    kinds: [
      for (final k in j['kinds'] as List)
        PlannerKind.fromJson(Map<String, dynamic>.from(k as Map)),
    ],
    tapCaptions: [for (final c in j['tapCaptions'] as List) c as String],
  );

  factory PlannerInfo.fallback() => const PlannerInfo(
    emoji: '🎉',
    tab: 'Events',
    name: 'Event Planner',
    hubTitle: 'Plan any event, together',
    hubSubtitle: 'Birthdays, weddings, office parties, meetups and tech events. Share one link, collect RSVPs, and keep the plan in one place.',
    start: 'Plan an event',
    kinds: [],
    tapCaptions: ['The playlist will be argued about.'],
  );

  PlannerKind kind(String id) {
    for (final k in kinds) {
      if (k.id == id) return k;
    }
    return kinds.isNotEmpty
        ? kinds.last
        : const PlannerKind(
            id: 'OTHER',
            label: 'Event',
            emoji: '🎉',
            tagline: 'Any reason is a good reason.',
            heroBg: Color(0xFF3A2F6B),
            heroFg: Color(0xFFF5F2FF),
            heroAccent: Color(0xFFFFB86B),
          );
  }
}

// ---------------------------------------------------------------- the date rule

const _dayMs = 86400000;

/// Whole days since 1970 for a date written YYYY-MM-DD.
int dayNumber(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]).millisecondsSinceEpoch ~/ _dayMs;
}

/// The festival's own day in a year, or null when the registry has no date for that year.
int? peakDay(FestivalCalendar cal, int year) {
  int utc(int y, int m, int d) =>
      DateTime.utc(y, m, d).millisecondsSinceEpoch ~/ _dayMs;
  switch (cal.rule) {
    case 'fixed':
      return utc(year, cal.month, cal.day);
    case 'nth-weekday':
      // Dart's weekday is 1 (Mon) to 7 (Sun). The registry uses 0 (Sun) to 6 (Sat).
      final first = DateTime.utc(year, cal.month, 1).weekday % 7;
      final offset = (cal.weekday - first + 7) % 7;
      return utc(year, cal.month, 1 + offset + (cal.nth - 1) * 7);
    case 'dates':
      for (final d in cal.dates) {
        if (d.startsWith('$year-')) return dayNumber(d);
      }
      return null;
  }
  return null;
}

/// The festival in season on a date, or null. A festival is in season from `before` days ahead of its day until
/// `after` days past it. When two overlap, the nearer festival day wins, and list order breaks a tie.
Festival? activeFestival(String day, List<Festival> festivals) {
  final today = dayNumber(day);
  final year = DateTime.utc(1970).add(Duration(days: today)).year;
  Festival? best;
  var bestDistance = 1 << 30;
  for (final f in festivals) {
    for (final y in [year - 1, year, year + 1]) {
      final peak = peakDay(f.calendar, y);
      if (peak == null) continue;
      if (today < peak - f.calendar.before || today > peak + f.calendar.after) {
        continue;
      }
      final distance = (today - peak).abs();
      if (best == null || distance < bestDistance) {
        best = f;
        bestDistance = distance;
      }
    }
  }
  return best;
}

/// Today in India as YYYY-MM-DD.
String todayInIndia([DateTime? now]) {
  final ist = (now ?? DateTime.now()).toUtc().add(
    const Duration(hours: 5, minutes: 30),
  );
  String p(int n) => n.toString().padLeft(2, '0');
  return '${ist.year}-${p(ist.month)}-${p(ist.day)}';
}

/// What the server sends with an exchange, so each event keeps the words and twist of the festival it was made
/// for, even after the season ends. An old server (or a test) that sends nothing gets the Christmas original.
class ExchangeVariant {
  const ExchangeVariant({
    required this.id,
    required this.emoji,
    required this.drawnMark,
    required this.copy,
    required this.particles,
    required this.mechanics,
    required this.teams,
  });

  final String id, emoji;
  final bool drawnMark;
  final FestivalCopy copy;
  final List<String> particles, teams;
  final FestivalMechanics mechanics;

  static ExchangeVariant get christmas => ExchangeVariant(
    id: 'christmas',
    emoji: '🎅',
    drawnMark: true,
    copy: FestivalCopy.christmas,
    particles: const ['❄️', '🎁', '⭐'],
    mechanics: const FestivalMechanics(intent: true),
    teams: const [],
  );

  factory ExchangeVariant.fromJson(Object? raw) {
    if (raw is! Map) return christmas;
    final j = Map<String, dynamic>.from(raw);
    try {
      return ExchangeVariant(
        id: j['id'] as String,
        emoji: j['emoji'] as String,
        drawnMark: (j['mark'] as String? ?? '').startsWith('painter:'),
        copy: FestivalCopy.fromJson(
          Map<String, dynamic>.from(j['copy'] as Map),
        ),
        particles: [
          for (final x in (j['particles'] as List? ?? const [])) x as String,
        ],
        mechanics: FestivalMechanics.fromJson(
          j['mechanics'] == null
              ? null
              : Map<String, dynamic>.from(j['mechanics'] as Map),
        ),
        teams: [for (final x in (j['teams'] as List? ?? const [])) x as String],
      );
    } catch (_) {
      return christmas;
    }
  }
}
