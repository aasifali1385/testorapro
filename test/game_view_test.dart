import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/core/widgets/celebration.dart';
import 'package:testora/app/data/demo/demo_games.dart';
import 'package:testora/app/data/models/player_progress.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/modules/game/bindings/game_binding.dart';
import 'package:testora/app/modules/game/views/game_view.dart';
import 'package:testora/app/routes/app_pages.dart';

void main() {
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 12, 1, 23, 50);
    Get.testMode = true;
    Get.put<TaskRepository>(
      DemoTaskRepository(delay: Duration.zero, clock: () => now),
    );
  });

  tearDown(Get.reset);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).first;
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  testWidgets('a goal goes locked → start → check → claim → earned', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en', 'US'),
        initialRoute: Routes.gameDetails('word-garden'),
        getPages: [
          GetPage(
            name: Routes.game,
            page: () => const GameView(),
            binding: GameBinding(),
          ),
        ],
      ),
    );
    await settle(tester);

    // Word Garden: Clear 3 levels (target 3) is the first reward goal.
    expect(find.text('Install first'), findsWidgets);
    expect(find.text('Start'), findsNothing);

    expect(find.bySemanticsLabel('Installed'), findsNothing);
    await tapText(tester, 'Install from Play Store');
    expect(find.text('Install first'), findsNothing);
    // The button stays as it was, with a tick on it.
    expect(find.text('Install from Play Store'), findsOneWidget);
    expect(find.byIcon(Icons.shop_rounded), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Installed')), findsWidgets);
    expect(find.text('Start'), findsWidgets);

    await tapText(tester, 'Start');
    expect(find.text('Check progress'), findsOneWidget);

    await tapText(tester, 'Check progress');
    expect(find.text('2 / 3 levels'), findsOneWidget);
    // The message must use the new progress, not the value before the check.
    expect(find.text('2 of 3 levels so far. Keep playing!'), findsOneWidget);

    await tapText(tester, 'Check progress');
    expect(find.text('Claim ₹3'), findsOneWidget);
    expect(find.text('Goal reached. Claim your reward!'), findsOneWidget);

    await tapText(tester, 'Claim ₹3');

    // The reward popup shows the amount, what it was for and the balance.
    expect(find.text('Reward collected!'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CelebrationLayer),
        matching: find.text('+₹3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Clear 3 levels · Word Garden'), findsOneWidget);
    expect(find.textContaining('Added to wallet · Balance ₹'), findsOneWidget);
    // The text ignores taps; the dimmed backdrop under it closes the popup.
    await tester.tap(
      find.text('Tap anywhere to continue'),
      warnIfMissed: false,
    );
    await settle(tester);
    expect(find.text('Reward collected!'), findsNothing);

    expect(find.text('Earned'), findsWidgets);

    // One goal a day: the next goal waits for tomorrow.
    expect(find.text('Unlocks in 10 min'), findsOneWidget);
    expect(find.text('Start'), findsNothing);

    // The top of the page counts the claim and explains the wait.
    final list = find.byType(CustomScrollView);
    await tester.drag(list, const Offset(0, 2000));
    await settle(tester);
    expect(find.text('1 of 3 goals done'), findsOneWidget);
    expect(find.text("Today's goal done!"), findsOneWidget);
    expect(find.text('The next goal unlocks in 10 min.'), findsOneWidget);

    // Past midnight the countdown notices and the next goal opens.
    now = now.add(const Duration(minutes: 15));
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.text("Today's goal done!"), findsNothing);
    await tester.drag(list, const Offset(0, -2000));
    await settle(tester);
    expect(find.text('Start'), findsOneWidget);

    // Let snackbars and the celebration finish before the test ends.
    await tester.pump(const Duration(seconds: 5));
  });

  /// Opens Word Garden with its ₹3 goal reached and [earned] already
  /// paid this month, without a plan (₹50 limit).
  Future<void> openNearLimit(WidgetTester tester, int earned) async {
    final game = demoGames.firstWhere((g) => g.id == 'word-garden');
    final progress = const PlayerProgress()
        .withGoal(
          game,
          game.installGoal,
          const GoalProgress(started: true, value: 1, claimed: true),
        )
        .withGoal(
          game,
          game.goals[1],
          const GoalProgress(started: true, value: 3),
        )
        .withTransaction(
          WalletTransaction(
            id: 'earlier',
            kind: TransactionKind.goalReward,
            amount: earned,
            createdAt: now,
          ),
        );
    Get.replace<TaskRepository>(
      DemoTaskRepository(
        savedJson: jsonEncode(progress.toJson()),
        delay: Duration.zero,
        clock: () => now,
      ),
    );
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en', 'US'),
        initialRoute: Routes.gameDetails('word-garden'),
        getPages: [
          GetPage(
            name: Routes.game,
            page: () => const GameView(),
            binding: GameBinding(),
          ),
        ],
      ),
    );
    await settle(tester);
  }

  testWidgets('a claim the limit cuts short says so first', (tester) async {
    await openNearLimit(tester, 49);
    expect(find.text('Claim ₹1'), findsOneWidget);
    expect(
      find.textContaining('Claiming now pays ₹1 instead of ₹3'),
      findsOneWidget,
    );
  });

  testWidgets('a used-up limit offers plans instead of a claim', (
    tester,
  ) async {
    await openNearLimit(tester, 50);
    expect(find.textContaining('Claim ₹'), findsNothing);
    expect(
      find.textContaining("You reached this month's earning limit"),
      findsOneWidget,
    );
    expect(find.text('See plans'), findsOneWidget);
  });
}
