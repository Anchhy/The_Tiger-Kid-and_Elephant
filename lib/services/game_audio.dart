import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum GameCue {
  tap('ui/click_001.ogg'),
  start('game/start.wav'),
  select('rpg/bookOpen.ogg'),
  correct('game/correct.wav'),
  incorrect('game/incorrect.wav'),
  reward('game/complete.wav'),
  victory('game/victory.wav'),
  // A capture consumes the only maze life. One falling phrase covers both.
  gameOver('game/capture.wav'),
  retry('ui/back_001.ogg');

  const GameCue(this.asset);
  final String asset;
}

abstract interface class EffectPlayer {
  Future<void> prepare(GameCue cue);
  Future<void> play(GameCue cue);
  Future<void> stop();
  Future<void> dispose();
}

/// Keep the short samples ready across level changes. Only one may sound.
class FlameEffects implements EffectPlayer {
  final _players = <GameCue, AudioPlayer>{};
  AudioPlayer? _active;

  @override
  Future<void> prepare(GameCue cue) async {
    await FlameAudio.audioCache.load(cue.asset);
    // Android SoundPool has no completion callback. Polling its position
    // would keep scheduling Flutter frames even on an idle Home screen.
    final player = AudioPlayer()
      ..positionUpdater = null
      ..audioCache = FlameAudio.audioCache;
    try {
      await player.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      );
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(0.65);
      await player.setSourceAsset(cue.asset);
      _players[cue] = player;
    } catch (_) {
      await player.dispose();
      rethrow;
    }
  }

  @override
  Future<void> play(GameCue cue) async {
    await stop();
    _active = _players[cue];
    await _active?.resume();
  }

  @override
  Future<void> stop() async {
    final previous = _active;
    _active = null;
    await previous?.stop();
  }

  @override
  Future<void> dispose() async {
    await Future.wait(_players.values.map((player) => player.dispose()));
    _players.clear();
  }
}

class GameAudio extends ChangeNotifier {
  GameAudio({
    required this.player,
    required this.readMuted,
    required this.saveMuted,
  });

  factory GameAudio.local({EffectPlayer? player}) {
    final preferences = SharedPreferencesAsync();
    const key = 'sound_muted';
    return GameAudio(
      player: player ?? FlameEffects(),
      readMuted: () => preferences.getBool(key),
      saveMuted: (value) => preferences.setBool(key, value),
    );
  }

  final EffectPlayer player;
  final Future<bool?> Function() readMuted;
  final Future<void> Function(bool) saveMuted;
  bool _muted = false;
  bool get muted => _muted;
  bool _disposed = false;
  int _generation = 0;
  Future<void>? _initialization;
  Future<void> _writes = Future.value();
  Future<void> _playback = Future.value();
  final _clock = Stopwatch()..start();
  GameCue? _last;
  int _lastTime = 0;

  Future<void> initialize() => _initialization ??= _load();

  Future<void> _load() async {
    await _safe(() async {
      final saved = await readMuted();
      if (!_disposed && _generation == 0 && saved == true) {
        _muted = true;
        notifyListeners();
      }
    });
    if (!_disposed) {
      await Future.wait([
        for (final cue in GameCue.values) _safe(() => player.prepare(cue)),
      ]);
    }
  }

  Future<void> play(GameCue cue) {
    if (_disposed || muted) return Future.value();
    final now = _clock.elapsedMilliseconds;
    // Only debounce UI taps. Two distinct correct answers or gate rewards
    // may arrive close together. Gameplay already rejects duplicate events.
    if (cue == GameCue.tap && _last == cue && now - _lastTime < 90) {
      return Future.value();
    }
    _last = cue;
    _lastTime = now;
    final generation = _generation;
    return _playback = _playback.then((_) async {
      await initialize();
      if (_disposed || muted || generation != _generation) return;
      await _safe(() => player.play(cue));
    });
  }

  Future<void> setMuted(bool value) {
    if (_disposed || _muted == value) return _writes;
    _generation++;
    _last = null;
    _muted = value;
    if (value) _playback = _playback.then((_) => _safe(player.stop));
    notifyListeners();
    return _writes = _writes.then((_) => _safe(() => saveMuted(value)));
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('Game audio unavailable: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_release());
    super.dispose();
  }

  Future<void> _release() async {
    await _initialization;
    await _playback;
    await _safe(player.dispose);
  }
}

class AudioScope extends InheritedWidget {
  const AudioScope({super.key, required this.audio, required super.child});
  final GameAudio audio;

  static GameAudio? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AudioScope>()?.audio;

  static void play(BuildContext context, GameCue cue) =>
      unawaited(of(context)?.play(cue));

  @override
  bool updateShouldNotify(AudioScope oldWidget) => oldWidget.audio != audio;
}
