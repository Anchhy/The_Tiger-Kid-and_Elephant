import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/game_audio.dart';
import 'game_theme.dart';

class SoundToggle extends StatelessWidget {
  const SoundToggle({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final audio = AudioScope.of(context);
    if (audio == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        final muted = audio.muted;
        final label = muted ? 'សំឡេងបិទ' : 'សំឡេងបើក';
        void toggle() {
          unawaited(audio.setMuted(!muted));
          if (muted) unawaited(audio.play(GameCue.tap));
        }

        final icon = AnimatedSwitcher(
          duration: const Duration(milliseconds: 140),
          child: Icon(
            muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            key: ValueKey(muted),
          ),
        );
        return Semantics(
          toggled: !muted,
          child: compact
              ? IconButton(
                  tooltip: label,
                  enableFeedback: false,
                  color: muted ? const Color(0xFFFFAE93) : sandstoneGold,
                  onPressed: toggle,
                  icon: icon,
                )
              : OutlinedButton.icon(
                  onPressed: toggle,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: darkJungle,
                    foregroundColor: muted
                        ? const Color(0xFFFFAE93)
                        : parchment,
                    enableFeedback: false,
                  ),
                  icon: icon,
                  label: Text(label),
                ),
        );
      },
    );
  }
}
