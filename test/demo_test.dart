import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/core/utils/money.dart';
import 'package:testora/app/core/utils/upi.dart';
import 'package:testora/app/data/demo/demo_games.dart';
import 'package:testora/app/data/demo/demo_plans.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/models/plan.dart';
import 'package:testora/app/data/models/player_progress.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/modules/wallet/controllers/wallet_controller.dart';

void main() {
  group('demo catalog', () {
    test('every game starts with a free install goal', () {
      for (final game in demoGames) {
        expect(game.goals.first.kind, GoalKind.install, reason: game.id);
        expect(game.installGoal.rewardPaise, 0, reason: game.id);
        expect(game.rewardGoalCount, greaterThan(0), reason: game.id);
      }
    });

    test('ids are unique and no goal pays for a store rating', () {
      expect(demoGames.map((g) => g.id).toSet().length, demoGames.length);
      for (final game in demoGames) {
        final ids = game.goals.map((g) => g.id).toList();
        expect(ids.toSet().length, ids.length, reason: game.id);
        for (final goal in game.goals) {
          final title = goal.title.toLowerCase();
          expect(title, isNot(contains('rating')));
          expect(title, isNot(contains('review')));
        }
      }
    });
  });

  group('DemoTaskRepository goals', () {
    late DemoTaskRepository repo;
    late DateTime now;
    final game = demoGames.firstWhere((g) => g.id == 'word-garden');
    final levels = game.goals[1]; // Clear 3 levels, ₹3.

    setUp(() {
      now = DateTime(2026, 12, 1, 10);
      repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    });

    PlayerProgress p() => repo.progress;
    GoalStatus status(GameGoal goal) => p().statusOf(game, goal, now);

    Future<void> finish(GameGoal goal) async {
      await repo.start(game, goal);
      while (status(goal) == GoalStatus.inProgress) {
        await repo.checkProgress(game, goal);
      }
      expect(await repo.claim(game, goal), isNotNull);
    }

    test('goals stay locked until the game is installed', () async {
      expect(status(levels), GoalStatus.locked);
      final before = p().balancePaise;
      await repo.start(game, game.installGoal);
      expect(p().isInstalled(game), isTrue);
      expect(status(game.installGoal), GoalStatus.claimed);
      expect(status(levels), GoalStatus.available);
      expect(p().balancePaise, before, reason: 'installing pays nothing');
    });

    test('start → check progress → claim credits the wallet once', () async {
      final before = p().balancePaise;
      await repo.start(game, game.installGoal);
      await repo.start(game, levels);
      expect(status(levels), GoalStatus.inProgress);

      await repo.checkProgress(game, levels);
      expect(p().progressOf(game, levels), 2);
      await repo.checkProgress(game, levels);
      expect(status(levels), GoalStatus.completed);
      expect(p().readyToClaim(game, now), 1);

      expect(await repo.claim(game, levels), isNotNull);
      expect(await repo.claim(game, levels), isNull);
      expect(status(levels), GoalStatus.claimed);
      expect(p().balancePaise, before + levels.rewardPaise);
      expect(p().goalsClaimed(game), 1);
      expect(p().earnedFrom(game), levels.rewardPaise);
    });

    test('changes stream emits every update', () async {
      final emitted = <PlayerProgress>[];
      final sub = repo.changes.listen(emitted.add);
      await repo.start(game, game.installGoal);
      await repo.start(game, levels);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(emitted.length, 2);
      expect(emitted.last.statusOf(game, levels, now), GoalStatus.inProgress);
    });

    test('one goal per game per day, in order', () async {
      final goals = game.rewardGoals.toList();
      await repo.start(game, game.installGoal);
      expect(status(goals[0]), GoalStatus.available);
      expect(status(goals[1]), GoalStatus.upcoming);
      expect(() => repo.start(game, goals[1]), throwsStateError);

      await finish(goals[0]);
      expect(p().doneToday(game, now), isTrue);
      expect(status(goals[1]), GoalStatus.tomorrow);
      expect(status(goals[2]), GoalStatus.upcoming);
      expect(() => repo.start(game, goals[1]), throwsStateError);
      expect(() => repo.checkProgress(game, goals[1]), throwsStateError);

      // Other games keep their own daily goal.
      final other = demoGames.firstWhere((g) => g.id == 'sky-racer');
      await repo.start(other, other.installGoal);
      expect(
        p().statusOf(other, other.rewardGoals.first, now),
        GoalStatus.available,
      );

      now = now.add(const Duration(days: 1));
      expect(p().doneToday(game, now), isFalse);
      expect(status(goals[1]), GoalStatus.available);
      expect(status(goals[2]), GoalStatus.upcoming);
      await finish(goals[1]);
      expect(status(goals[2]), GoalStatus.tomorrow);
    });

    test('untilTomorrow counts down to local midnight', () {
      expect(
        PlayerProgress.untilTomorrow(DateTime(2026, 12, 1, 18, 30)),
        const Duration(hours: 5, minutes: 30),
      );
    });

    test('progress is saved and restored', () async {
      String? saved;
      repo = DemoTaskRepository(
        delay: Duration.zero,
        onSave: (json) => saved = json,
      );
      await repo.start(game, game.installGoal);
      final restored = DemoTaskRepository(savedJson: saved);
      expect(restored.progress.isInstalled(game), isTrue);
      expect(restored.progress.balancePaise, repo.progress.balancePaise);
    });

    test('corrupt saved data falls back to the sample', () {
      final restored = DemoTaskRepository(savedJson: '{not json');
      expect(restored.progress.isInstalled(demoGames.first), isTrue);
    });
  });

  group('daily check-in', () {
    final day1 = DateTime(2026, 12, 1, 10);

    test('pays once a day and grows the streak', () async {
      var now = day1;
      final repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
      final start = repo.progress.balancePaise;

      final first = await repo.checkIn();
      expect(first!.amountPaise, PlayerProgress.checkInRewards[0]);
      expect(await repo.checkIn(), isNull, reason: 'twice in one day');

      now = day1.add(const Duration(days: 1));
      final second = await repo.checkIn();
      expect(second!.amountPaise, PlayerProgress.checkInRewards[1]);
      expect(repo.progress.streakOn(now), 2);
      expect(
        repo.progress.balancePaise,
        start + first.amountPaise + second.amountPaise,
      );
    });

    test('missing a day restarts the cycle', () {
      final p = const PlayerProgress().withCheckIn(day1);
      expect(p.streakOn(day1.add(const Duration(days: 1))), 1);
      expect(p.streakOn(day1.add(const Duration(days: 2))), 0);
      expect(p.nextCheckInDay(day1.add(const Duration(days: 2))), 1);
    });

    test('the cycle wraps after day 7', () {
      var p = const PlayerProgress();
      for (var i = 0; i < 7; i++) {
        p = p.withCheckIn(day1.add(Duration(days: i)));
      }
      final day8 = day1.add(const Duration(days: 7));
      expect(p.streakOn(day8), 7);
      expect(p.nextCheckInDay(day8), 1);
    });
  });

  group('plans', () {
    final starter = demoPlans[0], silver = demoPlans[1], gold = demoPlans[2];
    final game = demoGames.firstWhere((g) => g.id == 'word-garden');
    final levels = game.goals[1]; // Clear 3 levels, normally ₹3.
    late DateTime now;
    late DemoTaskRepository repo;

    setUp(() {
      now = DateTime(2026, 12, 12, 10);
      repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    });

    PlayerProgress p() => repo.progress;

    /// Plays every goal of every game, one round of games per day.
    Future<void> playEverything() async {
      for (final g in demoGames) {
        if (!p().isInstalled(g)) await repo.start(g, g.installGoal);
      }
      for (var day = 0; day < 6; day++) {
        for (final g in demoGames) {
          final goal = p().currentGoal(g);
          if (goal == null || p().doneToday(g, now)) continue;
          while (p().statusOf(g, goal, now) != GoalStatus.completed) {
            await repo.checkProgress(g, goal);
          }
          await repo.claim(g, goal);
        }
        now = now.add(const Duration(days: 1));
      }
    }

    test('cost more, pay more, and cap earnings at 2x the price', () {
      for (var i = 0; i < demoPlans.length; i++) {
        final plan = demoPlans[i];
        expect(plan.earnLimitPaise, plan.pricePaise * 2);
        if (i == 0) continue;
        expect(plan.pricePaise, greaterThan(demoPlans[i - 1].pricePaise));
        expect(plan.rewardPercent, greaterThan(demoPlans[i - 1].rewardPercent));
      }
    });

    test('Starter is half price through 31 December, then ₹49', () {
      final lastMinute = DateTime(2026, 12, 31, 23, 59);
      expect(starter.priceOn(lastMinute), 2450);
      expect(starter.priceOn(DateTime(2027)), 4900);
      // The offer changes the price only: a full month, the full 2x limit.
      expect(starter.endFor(lastMinute), DateTime(2027, 1, 31, 23, 59));
      expect(starter.earnLimitPaise, 9800);
      expect(silver.priceOn(lastMinute), 9900);
    });

    test('a month ends on the last day when the next one is shorter', () {
      expect(addMonth(DateTime(2027, 1, 31, 9)), DateTime(2027, 2, 28, 9));
      expect(addMonth(DateTime(2026, 12, 12)), DateTime(2027, 1, 12));
    });

    test('raises task rewards until it runs out, without renewing', () async {
      expect(p().rewardFor(levels, now), 300);
      await repo.joinPlan(starter, paymentRef: '123456789012');
      expect(p().activePlan(now)!.paidPaise, 2450);
      expect(p().activePlan(now)!.paymentRef, '123456789012');
      expect(p().rewardFor(levels, now), 450);
      expect(p().limitFor(now), 9800);

      now = DateTime(2027, 1, 11, 23);
      expect(p().activePlan(now), isNotNull, reason: 'a full month');
      now = DateTime(2027, 1, 12, 10);
      expect(p().activePlan(now), isNull);
      expect(p().rewardFor(levels, now), 300);
      expect(p().limitFor(now), PlayerProgress.noPlanLimitPaise);
    });

    test('a running plan can only move up, which starts a new limit', () async {
      await repo.joinPlan(silver);
      expect(() => repo.joinPlan(silver), throwsStateError);
      expect(() => repo.joinPlan(starter), throwsStateError);

      await playEverything();
      expect(p().earnedInPeriod(now), greaterThan(0));
      await repo.joinPlan(gold);
      expect(p().earnedInPeriod(now), 0);
      expect(p().limitLeft(now), gold.earnLimitPaise);

      now = p().membership!.endsAt;
      expect(p().canJoin(starter, now), isTrue);
    });

    test('a claim keeps what it paid after the plan changes', () async {
      await repo.joinPlan(silver);
      await repo.start(game, game.installGoal);
      await repo.checkProgress(game, levels);
      await repo.checkProgress(game, levels);
      final tx = await repo.claim(game, levels);
      expect(tx!.amountPaise, 600);
      await repo.joinPlan(gold);
      expect(p().earnedFrom(game), 600);
      // The other two goals (₹6 and ₹9) now pay 4x.
      expect(p().totalFor(game, now), 600 + 2400 + 3600);
    });

    for (final plan in demoPlans) {
      test(
        '${plan.name}: tasks can fill the limit but never pass it',
        () async {
          await repo.joinPlan(plan);
          await playEverything();
          expect(p().earnedInPeriod(now), plan.earnLimitPaise);

          // What is left stays unclaimed instead of paying ₹0.
          final waiting = demoGames.firstWhere((g) => !p().isFinished(g));
          final goal = p().currentGoal(waiting)!;
          expect(p().statusOf(waiting, goal, now), GoalStatus.completed);
          expect(p().readyToClaim(waiting, now), 0);
          expect(await repo.claim(waiting, goal), isNull);
        },
      );
    }

    test('the membership survives a JSON round trip', () async {
      await repo.joinPlan(gold);
      final copy = PlayerProgress.fromJson(
        jsonDecode(jsonEncode(p().toJson())) as Map<String, dynamic>,
      );
      expect(copy.toJson(), p().toJson());
      expect(copy.activePlan(now)!.planId, 'gold');
    });
  });

  group('withdrawal', () {
    test('needs the minimum and takes the whole balance', () async {
      var now = DateTime(2026, 12, 1, 10);
      final repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
      expect(repo.progress.canWithdraw, isFalse);
      expect(() => repo.withdraw('me@upi'), throwsStateError);

      // Finish goals, one per game each day, until the minimum is reached.
      for (final game in repo.games) {
        await repo.start(game, game.installGoal);
        for (final goal in game.rewardGoals) {
          if (repo.progress.canWithdraw) break;
          if (repo.progress.goal(game, goal).claimed) continue;
          now = now.add(const Duration(days: 1));
          await repo.start(game, goal);
          while (repo.progress.statusOf(game, goal, now) !=
              GoalStatus.completed) {
            await repo.checkProgress(game, goal);
          }
          expect(await repo.claim(game, goal), isNotNull);
        }
      }
      expect(repo.progress.canWithdraw, isTrue);
      final tx = await repo.withdraw('me@upi');
      expect(tx.kind, TransactionKind.withdrawal);
      expect(repo.progress.balancePaise, 0);
    });

    test('UPI IDs are validated', () {
      expect(WalletController.validateUpi('name@okbank'), isNull);
      expect(WalletController.validateUpi(''), isNotNull);
      expect(WalletController.validateUpi('not-an-id'), isNotNull);
      expect(WalletController.validateUpi('a@1'), isNotNull);
    });
  });

  test('PlayerProgress survives a JSON round trip', () {
    final p = DemoTaskRepository.sampleProgress(DateTime(2026, 12, 9));
    final copy = PlayerProgress.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
    );
    expect(copy.balancePaise, p.balancePaise);
    expect(copy.transactions.length, p.transactions.length);
    expect(copy.goalsClaimed(demoGames.first), 2);
    expect(copy.toJson(), p.toJson(), reason: 'claim dates survive too');
  });

  test('the sample has today\'s goal open in the first game', () {
    final now = DateTime(2026, 12, 9, 10);
    final p = DemoTaskRepository.sampleProgress(now);
    final game = demoGames.first;
    expect(p.doneToday(game, now), isFalse);
    final current = p.currentGoal(game)!;
    expect(p.statusOf(game, current, now), GoalStatus.inProgress);
  });

  test('UPI links and transaction IDs', () {
    expect(
      upiPayLink(
        upiId: 'shop@okbank',
        payeeName: 'Testora Pro',
        amountPaise: 2450,
        note: 'Testora Starter ABC234',
      ),
      'upi://pay?pa=shop%40okbank&pn=Testora%20Pro&am=24.50&cu=INR'
      '&tn=Testora%20Starter%20ABC234',
    );
    expect(parseUtr(' 1234 5678 9012 '), '123456789012');
    expect(parseUtr('12345678901'), isNull);
    expect(parseUtr('12345678901a'), isNull);
    expect(parseUtr(null), isNull);
  });

  test('formatRupees uses Indian digit grouping', () {
    expect(formatRupees(0), '₹0');
    expect(formatRupees(0, alwaysShowPaise: true), '₹0.00');
    expect(formatRupees(250), '₹2.50');
    expect(formatRupees(123456700), '₹12,34,567');
    expect(formatRupees(-150), '-₹1.50');
  });

  test('groupByDay groups newest-first entries by local day', () {
    WalletTransaction at(String id, DateTime time) => WalletTransaction(
      id: id,
      kind: TransactionKind.goalReward,
      amountPaise: 100,
      createdAt: time,
    );
    final days = groupByDay([
      at('a', DateTime(2026, 12, 9, 9)),
      at('b', DateTime(2026, 12, 8, 20)),
      at('c', DateTime(2026, 12, 8, 8)),
    ]);
    expect(days.length, 2);
    expect(days[0].day, DateTime(2026, 12, 9));
    expect(days[1].items.map((t) => t.id), ['b', 'c']);
  });
}
