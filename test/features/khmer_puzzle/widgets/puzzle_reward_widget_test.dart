import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tiger_kid_elephant/features/khmer_puzzle/khmer_puzzle.dart';
import 'package:tiger_kid_elephant/l10n/khmer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repository = KhmerPuzzleRepository();
  setUpAll(() async {
    await repository.getAllVocabulary();
    final fonts = FontLoader('Noto Sans Khmer')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/NotoSansKhmer-Bold.ttf'));
    await fonts.load();
  });

  for (final embedded in [true, false]) {
    for (final (size, hints) in [
      (const Size(320, 568), 2),
      (const Size(375, 667), 1),
      (const Size(768, 360), 0),
      (const Size(1024, 600), 0),
    ]) {
      testWidgets(
        'Khmer completion award at $size with $hints hints, embedded $embedded',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final events = <PuzzleCompletionEvent>[];
          final theme = AngkorPuzzleTheme.storybookThemeData();
          final request = const PuzzleDifficultyService()
              .buildRequestForCheckpoint(levelId: 'level_02', gateId: 'G3')!;
          await tester.pumpWidget(
            MaterialApp(
              locale: khmerLocale,
              supportedLocales: const [khmerLocale],
              localizationsDelegates: khmerLocalizationDelegates,
              theme: theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Noto Sans Khmer'),
              ),
              home: KhmerPuzzleScreen.fromRequest(
                request: request,
                repository: repository,
                onCompletionEvent: events.add,
                completionActionLabel: embedded
                    ? 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង'
                    : null,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(PuzzleRewardSummary), findsNothing);
          expect(find.text('ព្រៃឈើ'), findsNothing);
          Future<void> tap(Finder finder) async {
            await tester.ensureVisible(finder);
            await tester.tap(finder);
            await tester.pumpAndSettle();
          }

          for (var i = 0; i < hints; i++) {
            await tap(find.byType(HintButton));
          }
          await tap(find.byKey(ValueKey('bank_1')));
          await tap(find.byKey(ValueKey('bank_0')));
          await tap(find.text('ពិនិត្យចម្លើយ'));
          final reward = events.single.reward!;
          final score = [160, 140, 130][hints];
          expect(reward.totalScore, score);
          expect(find.text('ពិន្ទុ  ${khmerNumber(score)}'), findsOneWidget);
          expect(find.textContaining('ព្រៃឈើ'), findsWidgets);
          expect(
            reward.rewardBadge,
            ['Word Master', 'Golden Stele', 'Angkor Lotus'][hints],
          );
          expect(
            find.text(['ម្ចាស់ពាក្យ', 'សិលាចារឹកមាស', 'ផ្កាឈូកអង្គរ'][hints]),
            findsOneWidget,
          );
          expect(
            tester
                .widget<PuzzleStarsRow>(find.byType(PuzzleStarsRow))
                .earnedStars,
            3 - hints,
          );
          expect(tester.takeException(), isNull);
          expect(
            find.text(embedded ? 'ត្រឡប់ទៅផ្លូវខ្វាត់ខ្វែង' : 'បន្ត'),
            findsOneWidget,
          );
          if (embedded) {
            expect(find.byType(SyllableOrderingWidget), findsOneWidget);
            final latin = RegExp(r'[A-Za-z]');
            final nonKhmer = find.byType(Text).evaluate().where((element) {
              final text = element.widget as Text;
              return latin.hasMatch(
                text.data ?? text.textSpan?.toPlainText() ?? '',
              );
            });
            expect(nonKhmer, isEmpty);
          } else {
            expect(find.byType(PuzzleVictoryView), findsOneWidget);
          }
        },
      );
    }
  }
}
