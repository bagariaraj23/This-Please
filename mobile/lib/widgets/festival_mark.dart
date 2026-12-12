import 'package:material_ui/material_ui.dart';

import '../festival/festival.dart';
import 'santa_logo.dart';

/// The festival's badge: the drawn Santa at Christmas, the festival's emoji otherwise.
class FestivalMarkIcon extends StatelessWidget {
  const FestivalMarkIcon({super.key, required this.festival, this.size = 40});

  final Festival festival;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (festival.drawnMark) return SantaLogo(size: size);
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Text(
          festival.emoji,
          style: TextStyle(fontSize: size * 0.72, height: 1),
        ),
      ),
    );
  }
}

/// The raised disc in the middle of the bottom bar: the festival in season, or the Event Planner.
class CentreDisc extends StatelessWidget {
  const CentreDisc({
    super.key,
    required this.festival,
    required this.plannerEmoji,
    this.size = 58,
    this.selected = false,
  });

  final Festival? festival;
  final String plannerEmoji;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final f = festival;
    if (f != null && f.drawnMark) {
      return SantaDisc(size: size, selected: selected);
    }
    return SantaDisc(
      size: size,
      selected: selected,
      child: Text(
        f?.emoji ?? plannerEmoji,
        key: const ValueKey('centre-emoji'),
        style: TextStyle(fontSize: size * 0.5, height: 1),
      ),
    );
  }
}
