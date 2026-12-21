import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tiger_kid_elephant/services/game_audio.dart';

import 'recording_effects.dart';

void main() {
  test('every cue has a bundled offline sample', () {
    for (final cue in GameCue.values) {
      expect(File('assets/audio/${cue.asset}').lengthSync(), greaterThan(44));
    }
  });

  test(
    'initializes once, plays by default and suppresses duplicate taps',
    () async {
      final effects = RecordingEffects();
      final audio = effects.open();
      await Future.wait([audio.initialize(), audio.initialize()]);
      expect(effects.prepared, GameCue.values);
      expect(audio.muted, isFalse);
      await Future.wait([audio.play(GameCue.tap), audio.play(GameCue.tap)]);
      expect(effects.played, [GameCue.tap]);
      audio.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(effects.disposed, isTrue);
    },
  );

  test(
    'mute stops playback, survives reopening and unmute restores playback',
    () async {
      final effects = RecordingEffects();
      final audio = effects.open();
      await audio.play(GameCue.start);
      await audio.setMuted(true);
      for (final cue in GameCue.values) {
        await audio.play(cue);
      }
      expect(effects.stops, 1);
      expect(effects.played, [GameCue.start]);
      audio.dispose();
      final next = RecordingEffects()..saved.addAll(effects.saved);
      final reopened = next.open();
      await reopened.play(GameCue.victory);
      expect(reopened.muted, isTrue);
      expect(next.played, isEmpty);
      await reopened.setMuted(false);
      await reopened.play(GameCue.correct);
      expect(next.played, [GameCue.correct]);
      expect(next.saved, [true, false]);
      reopened.dispose();
    },
  );

  test('queued sounds are discarded on mute during startup', () async {
    final effects = RecordingEffects();
    final read = Completer<bool?>();
    final audio = GameAudio(
      player: effects,
      readMuted: () => read.future,
      saveMuted: (value) async => effects.saved.add(value),
    );
    final pending = audio.play(GameCue.correct);
    await audio.setMuted(true);
    await audio.setMuted(false);
    read.complete(true);
    await pending;
    expect(audio.muted, isFalse);
    expect(effects.saved, [true, false]);
    expect(effects.played, isEmpty);
    audio.dispose();
  });

  test(
    'missing assets and playback errors do not disable other cues',
    () async {
      final effects = RecordingEffects()
        ..missing = GameCue.start
        ..broken = GameCue.tap;
      final audio = effects.open();
      await audio.play(GameCue.start);
      await audio.play(GameCue.tap);
      await audio.play(GameCue.select);
      expect(effects.played, [GameCue.select]);
      audio.dispose();
    },
  );
}
