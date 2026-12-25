import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/core/utils/money.dart';
import 'package:testora/app/data/default_plans.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/models/plan.dart';
import 'package:testora/app/data/models/player_progress.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/modules/wallet/controllers/wallet_controller.dart';

import 'support/fake_task_repository.dart';
import 'support/test_games.dart';

void main() {
  group('goals', () {
    late FakeTaskRepository repo;
    late DateTime now;
    final game = testGames.firstWhere((g) => g.id == 'word-garden');
    final levels = game.goals[1]; // Clear 3 levels, ₹3.

    setUp(() {
      now = DateTime(2026, 12, 1, 10);
      repo = FakeTaskRepository(clock: () => now);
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
      final before = p().balance;
      await repo.start(game, game.installGoal);
      expect(p().isInstalled(game), isTrue);
      expect(status(game.installGoal), GoalStatus.claimed);
      expect(status(levels), GoalStatus.available);
      expect(p().balance, before, reason: 'installing pays nothing');
    });

    test('start → check progress → claim credits the wallet once', () async {
      final before = p().balance;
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
      expect(p().balance, before + levels.reward);
      expect(p().goalsClaimed(game), 1);
      expect(p().earnedFrom(game), levels.reward);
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
      final other = testGames.firstWhere((g) => g.id == 'sky-racer');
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
  });

  group('daily check-in', () {
    final day1 = DateTime(2026, 12, 1, 10);

    test('pays once a day and grows the streak', () async {
      var now = day1;
      final repo = FakeTaskRepository(clock: () => now);
      final start = repo.progress.balance;

      final first = await repo.checkIn();
      expect(first!.amount, PlayerProgress.checkInRewards[0]);
      expect(await repo.checkIn(), isNull, reason: 'twice in one day');

      now = day1.add(const Duration(days: 1));
      final second = await repo.checkIn();
      expect(second!.amount, PlayerProgress.checkInRewards[1]);
      expect(repo.progress.streakOn(now), 2);
      expect(repo.progress.balance, start + first.amount + second.amount);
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
    final starter = defaultPlans[0],
        silver = defaultPlans[1],
        gold = defaultPlans[2];
    final game = testGames.firstWhere((g) => g.id == 'word-garden');
    final levels = game.goals[1]; // Clear 3 levels, normally ₹3.
    late DateTime now;
    late FakeTaskRepository repo;

    setUp(() {
      now = DateTime(2026, 12, 12, 10);
      repo = FakeTaskRepository(clock: () => now);
    });

    PlayerProgress p() => repo.progress;

    /// Plays every goal of every game, one round of games per day.
    Future<void> playEverything() async {
      for (final g in testGames) {
        if (!p().isInstalled(g)) await repo.start(g, g.installGoal);
      }
      for (var day = 0; day < 6; day++) {
        for (final g in testGames) {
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
      for (var i = 0; i < defaultPlans.length; i++) {
        final plan = defaultPlans[i];
        expect(plan.earnLimit, plan.price * 2);
        if (i == 0) continue;
        expect(plan.price, greaterThan(defaultPlans[i - 1].price));
        expect(
          plan.rewardPercent,
          greaterThan(defaultPlans[i - 1].rewardPercent),
        );
      }
    });

    test('Starter is half price through 31 December, then ₹49', () {
      final lastMinute = DateTime(2026, 12, 31, 23, 59);
      expect(starter.priceOn(lastMinute), 25);
      expect(starter.priceOn(DateTime(2027)), 49);
      // The offer changes the price only: a full month, the full 2x limit.
      expect(starter.endFor(lastMinute), DateTime(2027, 1, 31, 23, 59));
      expect(starter.earnLimit, 98);
      expect(silver.priceOn(lastMinute), 99);
    });

    test('a month ends on the last day when the next one is shorter', () {
      expect(addMonth(DateTime(2027, 1, 31, 9)), DateTime(2027, 2, 28, 9));
      expect(addMonth(DateTime(2026, 12, 12)), DateTime(2027, 1, 12));
    });

    test('raises task rewards until it runs out, without renewing', () async {
      expect(p().rewardFor(levels, now), 3);
      await repo.joinPlan(starter, paymentRef: '123456789012');
      expect(p().activePlan(now)!.paid, 25);
      expect(p().activePlan(now)!.paymentRef, '123456789012');
      // 150% of ₹3 is ₹4.50, paid as ₹5.
      expect(p().rewardFor(levels, now), 5);
      expect(p().limitFor(now), 98);

      now = DateTime(2027, 1, 11, 23);
      expect(p().activePlan(now), isNotNull, reason: 'a full month');
      now = DateTime(2027, 1, 12, 10);
      expect(p().activePlan(now), isNull);
      expect(p().rewardFor(levels, now), 3);
      expect(p().limitFor(now), PlayerProgress.noPlanLimit);
    });

    test('a running plan can only move up, which starts a new limit', () async {
      await repo.joinPlan(silver);
      expect(() => repo.joinPlan(silver), throwsStateError);
      expect(() => repo.joinPlan(starter), throwsStateError);

      await playEverything();
      expect(p().earnedInPeriod(now), greaterThan(0));
      await repo.joinPlan(gold);
      expect(p().earnedInPeriod(now), 0);
      expect(p().limitLeft(now), gold.earnLimit);

      now = p().membership!.endsAt;
      expect(p().canJoin(starter, now), isTrue);
    });

    test('a claim keeps what it paid after the plan changes', () async {
      await repo.joinPlan(silver);
      await repo.start(game, game.installGoal);
      await repo.checkProgress(game, levels);
      await repo.checkProgress(game, levels);
      final tx = await repo.claim(game, levels);
      expect(tx!.amount, 6);
      await repo.joinPlan(gold);
      expect(p().earnedFrom(game), 6);
      // The other two goals (₹6 and ₹9) now pay 4x.
      expect(p().totalFor(game, now), 6 + 24 + 36);
    });

    for (final plan in defaultPlans) {
      test(
        '${plan.name}: tasks can fill the limit but never pass it',
        () async {
          await repo.joinPlan(plan);
          await playEverything();
          expect(p().earnedInPeriod(now), plan.earnLimit);

          // What is left stays unclaimed instead of paying ₹0.
          final waiting = testGames.firstWhere((g) => !p().isFinished(g));
          final goal = p().currentGoal(waiting)!;
          expect(p().statusOf(waiting, goal, now), GoalStatus.completed);
          expect(p().readyToClaim(waiting, now), 0);
          expect(await repo.claim(waiting, goal), isNull);
        },
      );
    }
  });

  group('withdrawal', () {
    test('needs the minimum and takes the whole balance', () async {
      var now = DateTime(2026, 12, 1, 10);
      final repo = FakeTaskRepository(clock: () => now);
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
      expect(repo.progress.balance, 0);
    });

    test('UPI IDs are validated', () {
      expect(WalletController.validateUpi('name@okbank'), isNull);
      expect(WalletController.validateUpi(''), isNotNull);
      expect(WalletController.validateUpi('not-an-id'), isNotNull);
      expect(WalletController.validateUpi('a@1'), isNotNull);
    });
  });

  test('formatRupees uses Indian digit grouping', () {
    expect(formatRupees(0), '₹0');
    expect(formatRupees(25), '₹25');
    expect(formatRupees(1234567), '₹12,34,567');
    expect(formatRupees(-150), '-₹150');
  });

  test('groupByDay groups newest-first entries by local day', () {
    WalletTransaction at(String id, DateTime time) => WalletTransaction(
      id: id,
      kind: TransactionKind.goalReward,
      amount: 1,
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
