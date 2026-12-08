import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'game_theme.dart';

class GameplayHud extends StatelessWidget {
  const GameplayHud({
    super.key,
    required this.clearedGates,
    required this.gateCount,
  });

  final ValueListenable<int> clearedGates;
  final int gateCount;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: clearedGates,
      builder: (context, cleared, _) => Semantics(
        liveRegion: true,
        label: '$cleared of $gateCount puzzle gates cleared',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: jungleGreen,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: sandstoneGold),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/icons/icon_checkpoint_stele.png',
                  height: 20,
                ),
                const SizedBox(width: 6),
                Text(
                  '$cleared / $gateCount gates',
                  style: const TextStyle(color: parchment),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
