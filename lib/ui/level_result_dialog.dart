import 'package:material_ui/material_ui.dart';

import '../features/gameplay/character_sprites.dart';
import '../features/gameplay/level_outcome_events.dart';
import '../features/gameplay/maze_skin.dart';
import '../l10n/khmer.dart';
import '../services/game_audio.dart';
import 'feedback_pop.dart';
import 'game_theme.dart';

enum LevelResultAction { restart, levels, home }

class LevelResultDialog extends StatefulWidget {
  const LevelResultDialog({
    super.key,
    required this.levelTitle,
    required this.outcome,
    required this.canLeaveLevel,
    this.skin,
    this.score,
    this.nextUnlock,
    this.progressSaved,
    this.retrySave,
  });

  final String levelTitle;
  final MazeSkin? skin;
  final LevelOutcome outcome;
  final bool canLeaveLevel;
  final int? score;
  final int? nextUnlock;
  final Future<bool>? progressSaved;
  final Future<bool> Function()? retrySave;

  @override
  State<LevelResultDialog> createState() => _LevelResultDialogState();
}

class _LevelResultDialogState extends State<LevelResultDialog> {
  late Future<bool>? _progressSaved = widget.progressSaved;

  void _retrySave() {
    AudioScope.play(context, GameCue.tap);
    final retry = widget.retrySave?.call();
    setState(() {
      _progressSaved = retry;
    });
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<bool>(future: _progressSaved, builder: _buildResult);

  Widget _buildResult(BuildContext context, AsyncSnapshot<bool> save) {
    final won = widget.outcome == LevelOutcome.elephantReached;
    final skin = widget.skin;
    final saving =
        _progressSaved != null && save.connectionState != ConnectionState.done;
    final saveFailed = _progressSaved != null && !saving && save.data != true;

    void choose(LevelResultAction action) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        AudioScope.play(
          context,
          action == LevelResultAction.restart ? GameCue.retry : GameCue.tap,
        );
        Navigator.of(context).pop(action);
      }
    }

    return PopScope<LevelResultAction>(
      canPop: widget.canLeaveLevel && !saving,
      child: Dialog(
        backgroundColor: parchment,
        insetPadding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 460),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: sandstoneGold, width: 2.2),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (skin != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: mazePanel(skin, radius: 14),
                  child: Text(
                    '${skin.nameKm}  •  ${skin.nameEn}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: parchment,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              FeedbackPop(
                key: ValueKey(widget.outcome),
                celebrate: won,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    if (skin != null && won)
                      Image.asset(
                        '${MazeSkin.iconPrefix}star.png',
                        height: 34,
                        excludeFromSemantics: true,
                      ),
                    if (skin != null && won) ...[
                      Image.asset(
                        '${MazeSkin.artPrefix}kid_happy.png',
                        height: 82,
                        excludeFromSemantics: true,
                      ),
                      Image.asset(
                        '${MazeSkin.artPrefix}elephant_happy.png',
                        height: 84,
                        excludeFromSemantics: true,
                      ),
                    ] else
                      for (final sprite
                          in won
                              ? [
                                  CharacterSprites.kidCelebrate,
                                  CharacterSprites.elephant,
                                ]
                              : [CharacterSprites.kidStartled])
                        Image.asset(
                          CharacterSprites.asset(sprite),
                          height: skin == null ? 52 : 76,
                          excludeFromSemantics: true,
                        ),
                    if (skin != null && won)
                      Image.asset(
                        '${MazeSkin.iconPrefix}star.png',
                        height: 34,
                        excludeFromSemantics: true,
                      ),
                  ],
                ),
              ),
              Text(
                won ? 'ជ័យជម្នះ' : 'ល្បែងបានបញ្ចប់',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                won ? 'បានបញ្ចប់${widget.levelTitle}' : widget.levelTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                won ? 'កុមារបានទៅដល់ដំរីហើយ។' : 'ខ្លាចាប់កុមារបានហើយ។',
                textAlign: TextAlign.center,
              ),
              if (widget.score case final score?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (skin != null) ...[
                        Image.asset(
                          '${MazeSkin.iconPrefix}star.png',
                          height: 22,
                          excludeFromSemantics: true,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          'ពិន្ទុសរុប ${khmerNumber(score)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              if (won &&
                  !saving &&
                  save.data == true &&
                  widget.nextUnlock != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'បានដោះសោ${levelTitleKm(widget.nextUnlock!)}',
                    style: const TextStyle(
                      color: jungleGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (saving) const Text('កំពុងរក្សាទុកវឌ្ឍនភាព…'),
              if (saveFailed) ...[
                const Text('មិនអាចរក្សាទុកវឌ្ឍនភាពបានទេ។'),
                TextButton(
                  onPressed: widget.retrySave == null ? null : _retrySave,
                  child: const Text('សាករក្សាទុកម្ដងទៀត'),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () => choose(LevelResultAction.restart),
                    icon: const Icon(Icons.replay),
                    label: Text(won ? 'លេងម្ដងទៀត' : 'សាកម្ដងទៀត'),
                  ),
                  if (widget.canLeaveLevel) ...[
                    OutlinedButton.icon(
                      onPressed: saving
                          ? null
                          : () => choose(LevelResultAction.levels),
                      icon: const Icon(Icons.list_alt_rounded),
                      label: const Text('ជ្រើសរើសកម្រិត'),
                    ),
                    OutlinedButton.icon(
                      onPressed: saving
                          ? null
                          : () => choose(LevelResultAction.home),
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('ទំព័រដើម'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
