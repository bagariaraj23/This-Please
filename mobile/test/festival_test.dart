import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uphaar/festival/festival.dart';
import 'package:uphaar/main.dart' show isLinkPath, safeNext;
import 'package:uphaar/providers/festival_provider.dart';
import 'package:uphaar/shell.dart';

FestivalRegistry _registry() =>
    FestivalRegistry.parse(File('assets/festivals.json').readAsStringSync());

void main() {
  test('the bundled registry is identical to the shared one', () {
    expect(
      File('assets/festivals.json').readAsStringSync(),
      File('../festivals/festivals.json').readAsStringSync(),
    );
  });

  test('the resolver agrees with the shared date vectors', () {
    final r = _registry();
    final vectors = jsonDecode(
      File('../festivals/test-vectors.json').readAsStringSync(),
    ) as List;
    for (final v in vectors) {
      final m = v as Map;
      expect(
        r.active(m['day'] as String)?.id,
        m['festival'],
        reason: '${m['day']}',
      );
    }
  });

  group('provider', () {
    FestivalProvider make(DateTime day, {bool dev = true}) =>
        FestivalProvider(_registry(), clock: () => day, devTools: dev);

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test(
      'follows the calendar, and the planner is the centre out of season',
      () {
        expect(make(DateTime(2026, 12, 12)).active?.id, 'christmas');
        final off = make(DateTime(2026, 6, 15));
        expect(off.active, isNull);
        expect(off.centreLabel, _registry().planner.tab);
        expect(AppShell.centrePath(off.active != null), '/events');
        expect(AppShell.centrePath(true), '/santa');
      },
    );

    test(
      'a developer override wins; without dev tools it is ignored',
      () async {
        final dev = make(DateTime(2026, 6, 15));
        await dev.setDevOverride('diwali');
        expect(dev.active?.id, 'diwali');
        await dev.setDevOverride('none');
        expect(dev.active, isNull);
        final prod = make(DateTime(2026, 6, 15), dev: false);
        await prod.setDevOverride('diwali');
        expect(prod.active, isNull);
      },
    );

    test('turning the festival look off removes the palette only', () async {
      final p = make(DateTime(2026, 12, 12));
      expect(p.palette(Brightness.light), isNotNull);
      await p.setUseFestivalLook(false);
      expect(p.palette(Brightness.light), isNull);
      expect(p.active?.id, 'christmas');
    });
  });

  test('every festival has light and dark palettes', () {
    for (final f in _registry().festivals) {
      for (final b in Brightness.values) {
        expect(f.palette(b).festivalId, f.id, reason: '${f.id} $b');
      }
    }
  });

  test('event links survive sign-in', () {
    expect(isLinkPath('/e/ABC123'), isTrue);
    expect(isLinkPath('/events/ABC123'), isTrue);
    expect(safeNext('/e/ABC123'), '/e/ABC123');
    expect(safeNext('//evil.com'), isNull);
    expect(AppShell.indexFor('/events'), 2);
    expect(AppShell.indexFor('/e/ABC123'), 2);
  });
}
