import 'package:tiger_kid_elephant/services/game_audio.dart';

class RecordingEffects implements EffectPlayer {
  final prepared = <GameCue>[];
  final played = <GameCue>[];
  final saved = <bool>[];
  int stops = 0;
  bool disposed = false;
  GameCue? missing;
  GameCue? broken;

  GameAudio open() => GameAudio(
    player: this,
    readMuted: () async => saved.lastOrNull,
    saveMuted: (value) async => saved.add(value),
  );

  @override
  Future<void> prepare(GameCue cue) async {
    if (cue == missing) throw StateError('Missing sample');
    prepared.add(cue);
  }

  @override
  Future<void> play(GameCue cue) async {
    if (cue == broken) throw StateError('Playback failed');
    if (prepared.contains(cue)) played.add(cue);
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async => disposed = true;
}
