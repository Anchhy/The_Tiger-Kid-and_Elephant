import 'dart:async';

import 'package:flame/game.dart';

enum LevelOutcome { tigerCaughtKid, elephantReached }

/// Add this to a Flame game to report the first outcome of a level attempt.
mixin LevelOutcomeEvents on FlameGame {
  final _outcomes = StreamController<LevelOutcome>.broadcast();

  Stream<LevelOutcome> get outcomes => _outcomes.stream;
  LevelOutcome? get outcome => _outcome;
  LevelOutcome? _outcome;

  void reportOutcome(LevelOutcome outcome) {
    if (_outcome != null || _outcomes.isClosed) return;
    _outcome = outcome;
    _outcomes.add(outcome);
  }

  /// Forgets the current outcome so a retried attempt can report its own.
  /// Listeners on [outcomes] stay subscribed.
  void clearOutcome() => _outcome = null;

  @override
  void onDispose() {
    unawaited(_outcomes.close());
    super.onDispose();
  }
}
