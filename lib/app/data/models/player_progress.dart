import 'dart:math';

import 'game_offer.dart';
import 'plan.dart';
import 'referral.dart';
import 'wallet_transaction.dart';

/// Progress on one goal.
class GoalProgress {
  const GoalProgress({
    this.started = false,
    this.value = 0,
    this.claimed = false,
    this.claimedAt,
    this.paidPaise,
  });

  final bool started;
  final int value;
  final bool claimed;

  /// When the reward was claimed. Drives the one-goal-a-day rule.
  final DateTime? claimedAt;

  /// What the claim paid. It depends on the plan at the time, so it can differ
  /// from the goal's normal reward.
  final int? paidPaise;

  GoalProgress copyWith({
    bool? started,
    int? value,
    bool? claimed,
    DateTime? claimedAt,
    int? paidPaise,
  }) {
    return GoalProgress(
      started: started ?? this.started,
      value: value ?? this.value,
      claimed: claimed ?? this.claimed,
      claimedAt: claimedAt ?? this.claimedAt,
      paidPaise: paidPaise ?? this.paidPaise,
    );
  }

  Map<String, dynamic> toJson() => {
    'started': started,
    'value': value,
    'claimed': claimed,
    'claimedAt': claimedAt?.toIso8601String(),
    'paidPaise': paidPaise,
  };

  factory GoalProgress.fromJson(Map<String, dynamic> json) {
    final claimedAt = json['claimedAt'] as String?;
    return GoalProgress(
      started: json['started'] as bool? ?? false,
      value: json['value'] as int? ?? 0,
      claimed: json['claimed'] as bool? ?? false,
      claimedAt: claimedAt == null ? null : DateTime.parse(claimedAt),
      paidPaise: json['paidPaise'] as int?,
    );
  }
}

/// Everything the player has done: goal progress, wallet history, the daily
/// check-in streak and their plan.
///
/// Immutable and free of Flutter/GetX, so all the rules live here and are
/// unit-tested. Repositories store it; controllers read it.
class PlayerProgress {
  const PlayerProgress({
    this.goals = const {},
    this.transactions = const [],
    this.checkInStreak = 0,
    this.lastCheckIn,
    this.membership,
    this.referrals = const Referrals(),
  });

  /// Keyed by [keyOf], since goal ids such as `install` repeat across games.
  final Map<String, GoalProgress> goals;

  /// Newest first.
  final List<WalletTransaction> transactions;

  /// Consecutive days checked in, as of [lastCheckIn].
  final int checkInStreak;
  final DateTime? lastCheckIn;

  /// The latest plan joined. It may have run out: see [activePlan].
  final Membership? membership;

  /// Refer and earn: the player's code and the friends they invited.
  final Referrals referrals;

  /// Most that tasks can pay per calendar month without a plan.
  static const noPlanLimitPaise = 5000;

  /// Daily check-in rewards in paise, for days 1 to 7 of a cycle.
  static const checkInRewards = [50, 50, 100, 100, 150, 150, 300];

  /// Smallest balance that can be withdrawn.
  static const minWithdrawPaise = 3000;

  static String keyOf(GameOffer game, GameGoal goal) => '${game.id}/${goal.id}';

  // ---- Goals ----

  GoalProgress goal(GameOffer game, GameGoal goal) =>
      goals[keyOf(game, goal)] ?? const GoalProgress();

  bool isInstalled(GameOffer game) =>
      goal(game, game.installGoal).value >= game.installGoal.target;

  int progressOf(GameOffer game, GameGoal g) =>
      min(goal(game, g).value, g.target);

  /// The goal to work on in [game]: the first one not yet claimed. Goals
  /// unlock one at a time, in order. Null once every goal is claimed.
  GameGoal? currentGoal(GameOffer game) {
    for (final g in game.rewardGoals) {
      if (!goal(game, g).claimed) return g;
    }
    return null;
  }

  /// True if a goal in [game] was claimed on [now]'s day. A player can finish
  /// one goal per game each day; installing doesn't count.
  bool doneToday(GameOffer game, DateTime now) => game.rewardGoals.any((g) {
    final at = goal(game, g).claimedAt;
    return at != null && _sameDay(at, now);
  });

  GoalStatus statusOf(GameOffer game, GameGoal g, DateTime now) {
    final p = goal(game, g);
    if (p.claimed) return GoalStatus.claimed;
    if (g.kind != GoalKind.install) {
      if (!isInstalled(game)) return GoalStatus.locked;
      if (currentGoal(game)?.id != g.id) return GoalStatus.upcoming;
      if (doneToday(game, now)) return GoalStatus.tomorrow;
    }
    if (p.value >= g.target) return GoalStatus.completed;
    if (p.started) return GoalStatus.inProgress;
    return GoalStatus.available;
  }

  int goalsClaimed(GameOffer game) =>
      game.rewardGoals.where((g) => goal(game, g).claimed).length;

  int earnedFrom(GameOffer game) => game.rewardGoals
      .where((g) => goal(game, g).claimed)
      .fold(0, (sum, g) => sum + (goal(game, g).paidPaise ?? g.rewardPaise));

  /// What every goal in [game] adds up to: the amount already paid for claimed
  /// goals, and today's plan rate for the rest.
  int totalFor(GameOffer game, DateTime now) =>
      earnedFrom(game) +
      game.rewardGoals
          .where((g) => !goal(game, g).claimed)
          .fold(0, (sum, g) => sum + rewardFor(g, now));

  bool isFinished(GameOffer game) =>
      game.rewardGoalCount > 0 && goalsClaimed(game) == game.rewardGoalCount;

  /// Goals that can be claimed now in [game] (at most one: today's). None
  /// while the earning limit is used up.
  int readyToClaim(GameOffer game, DateTime now) => limitLeft(now) == 0
      ? 0
      : game.rewardGoals
            .where((g) => statusOf(game, g, now) == GoalStatus.completed)
            .length;

  /// Time left until goals locked by [doneToday] open again (local midnight).
  static Duration untilTomorrow(DateTime now) {
    final local = now.toLocal();
    return DateTime(local.year, local.month, local.day + 1).difference(local);
  }

  PlayerProgress withGoal(GameOffer game, GameGoal g, GoalProgress value) {
    return _copy(goals: {...goals, keyOf(game, g): value});
  }

  // ---- Plans ----

  /// The plan running at [now], or null.
  Membership? activePlan(DateTime now) {
    final m = membership;
    return m != null && m.isActiveOn(now) ? m : null;
  }

  /// A player without a running plan can join any; one with a plan can only
  /// move up. Joining starts a new month and a new earning limit.
  bool canJoin(Plan plan, DateTime now) {
    final active = activePlan(now);
    return active == null || plan.earnLimitPaise > active.earnLimitPaise;
  }

  /// What [g] pays on the player's plan, before the earning limit.
  int rewardFor(GameGoal g, DateTime now) =>
      g.rewardPaise * (activePlan(now)?.rewardPercent ?? 100) ~/ 100;

  /// What claiming [g] pays right now: never more than the limit allows.
  int payoutFor(GameGoal g, DateTime now) =>
      min(rewardFor(g, now), limitLeft(now));

  /// Most that tasks can pay in the current period.
  int limitFor(DateTime now) =>
      activePlan(now)?.earnLimitPaise ?? noPlanLimitPaise;

  /// Task rewards paid since the period began. Check-in bonuses are extra and
  /// don't count.
  int earnedInPeriod(DateTime now) {
    final start = _periodStart(now);
    return transactions
        .where((t) => t.kind == TransactionKind.goalReward)
        .where((t) => !t.createdAt.isBefore(start))
        .fold(0, (sum, t) => sum + t.amountPaise);
  }

  int limitLeft(DateTime now) => max(0, limitFor(now) - earnedInPeriod(now));

  /// The plan's start, or the 1st of the month without one (but not before
  /// the last plan ended, so its earnings aren't counted again).
  DateTime _periodStart(DateTime now) {
    final active = activePlan(now);
    if (active != null) return active.startedAt;
    final local = now.toLocal();
    final month = DateTime(local.year, local.month);
    final ended = membership?.endsAt;
    return ended != null && ended.isAfter(month) ? ended : month;
  }

  PlayerProgress withMembership(Membership value) => _copy(membership: value);

  PlayerProgress withReferrals(Referrals value) => _copy(referrals: value);

  // ---- Wallet ----

  int get balancePaise => transactions.fold(0, (sum, t) => sum + t.amountPaise);

  int get totalEarnedPaise => transactions
      .where((t) => t.isCredit)
      .fold(0, (sum, t) => sum + t.amountPaise);

  int get goalsCompleted =>
      transactions.where((t) => t.kind == TransactionKind.goalReward).length;

  bool get canWithdraw => balancePaise >= minWithdrawPaise;

  Iterable<WalletTransaction> _on(DateTime day) =>
      transactions.where((t) => _sameDay(t.createdAt, day));

  int earnedOn(DateTime day) =>
      _on(day)
          .where((t) => t.isCredit)
          .fold(0, (sum, t) => sum + t.amountPaise);

  int goalsDoneOn(DateTime day) =>
      _on(day).where((t) => t.kind == TransactionKind.goalReward).length;

  /// Adds [transaction] with its running balance filled in.
  PlayerProgress withTransaction(WalletTransaction transaction) {
    final entry = WalletTransaction(
      id: transaction.id,
      kind: transaction.kind,
      title: transaction.title,
      subtitle: transaction.subtitle,
      amountPaise: transaction.amountPaise,
      createdAt: transaction.createdAt,
      balanceAfterPaise: balancePaise + transaction.amountPaise,
    );
    return _copy(transactions: [entry, ...transactions]);
  }

  // ---- Daily check-in ----

  bool checkedInOn(DateTime day) =>
      lastCheckIn != null && _sameDay(lastCheckIn!, day);

  bool canCheckIn(DateTime now) => !checkedInOn(now);

  /// The streak as the player sees it today: 0 once a day is missed.
  int streakOn(DateTime now) {
    final last = lastCheckIn;
    if (last == null) return 0;
    if (_sameDay(last, now) || _sameDay(last, _yesterday(now))) {
      return checkInStreak;
    }
    return 0;
  }

  /// Which day of the 7-day cycle the next check-in is (1 to 7).
  int nextCheckInDay(DateTime now) => streakOn(now) % 7 + 1;

  /// Which day of the cycle today's check-in was, or 0 if not checked in.
  int todayCheckInDay(DateTime now) =>
      checkedInOn(now) ? (checkInStreak - 1) % 7 + 1 : 0;

  int nextCheckInReward(DateTime now) =>
      checkInRewards[nextCheckInDay(now) - 1];

  PlayerProgress withCheckIn(DateTime now) {
    return _copy(checkInStreak: streakOn(now) + 1, lastCheckIn: now);
  }

  // ---- Helpers ----

  PlayerProgress _copy({
    Map<String, GoalProgress>? goals,
    List<WalletTransaction>? transactions,
    int? checkInStreak,
    DateTime? lastCheckIn,
    Membership? membership,
    Referrals? referrals,
  }) {
    return PlayerProgress(
      goals: goals ?? this.goals,
      transactions: transactions ?? this.transactions,
      checkInStreak: checkInStreak ?? this.checkInStreak,
      lastCheckIn: lastCheckIn ?? this.lastCheckIn,
      membership: membership ?? this.membership,
      referrals: referrals ?? this.referrals,
    );
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal(), y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }

  static DateTime _yesterday(DateTime now) {
    final local = now.toLocal();
    return DateTime(local.year, local.month, local.day - 1, 12);
  }

  Map<String, dynamic> toJson() => {
    'goals': {for (final e in goals.entries) e.key: e.value.toJson()},
    'transactions': [for (final t in transactions) t.toJson()],
    'checkInStreak': checkInStreak,
    'lastCheckIn': lastCheckIn?.toIso8601String(),
    'membership': membership?.toJson(),
    'referrals': referrals.toJson(),
  };

  factory PlayerProgress.fromJson(Map<String, dynamic> json) {
    final goals = (json['goals'] as Map<String, dynamic>? ?? const {});
    final last = json['lastCheckIn'] as String?;
    final membership = json['membership'] as Map<String, dynamic>?;
    final referrals = json['referrals'] as Map<String, dynamic>?;
    return PlayerProgress(
      goals: {
        for (final e in goals.entries)
          e.key: GoalProgress.fromJson(e.value as Map<String, dynamic>),
      },
      transactions: [
        for (final t in json['transactions'] as List<dynamic>? ?? const [])
          WalletTransaction.fromJson(t as Map<String, dynamic>),
      ],
      checkInStreak: json['checkInStreak'] as int? ?? 0,
      lastCheckIn: last == null ? null : DateTime.parse(last),
      membership: membership == null ? null : Membership.fromJson(membership),
      referrals: referrals == null
          ? const Referrals()
          : Referrals.fromJson(referrals),
    );
  }
}
