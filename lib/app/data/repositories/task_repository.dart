import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../demo/demo_games.dart';
import '../demo/demo_plans.dart';
import '../models/game_offer.dart';
import '../models/plan.dart';
import '../models/player_progress.dart';
import '../models/referral.dart';
import '../models/wallet_transaction.dart';

/// The app's single source of game offers and player progress.
///
/// Plain Dart on purpose (no GetX types), so it can be backed by any server
/// and tested without Flutter. Controllers listen to [changes] and keep their
/// own reactive copy. Pick the implementation in `main.dart`.
abstract class TaskRepository {
  List<GameOffer> get games;
  GameOffer? gameById(String id);

  /// Monthly plans, cheapest first.
  List<Plan> get plans;
  Plan? planById(String? id);

  /// Replaces the plans on sale with the server's list.
  void setPlans(List<Plan> plans);

  /// Takes over the plan the server has saved for the player. The server
  /// decides, so this isn't checked against the current plan.
  void setMembership(Membership membership);

  /// The latest progress.
  PlayerProgress get progress;

  /// Emits the new progress after every change.
  Stream<PlayerProgress> get changes;

  /// The current time, as the repository sees it. Daily rules (one goal per
  /// game per day, check-in) use this, so tests can move the clock.
  DateTime now();

  /// Install the game, or start working on a goal. Throws [StateError] if
  /// the goal isn't open today (see [PlayerProgress.statusOf]). False when
  /// the game to install isn't on the phone, so the store must be opened.
  Future<bool> start(GameOffer game, GameGoal goal);

  /// Ask the publisher how far the player has got. Throws [StateError] if
  /// the goal isn't open today.
  Future<void> checkProgress(GameOffer game, GameGoal goal);

  /// Adds a completed goal's reward to the wallet, at the plan's rate and
  /// within its earning limit. Null if not claimable.
  Future<WalletTransaction?> claim(GameOffer game, GameGoal goal);

  /// Joins [plan] for a month (or until its free offer ends). Throws
  /// [StateError] if the player can't move to it (see
  /// [PlayerProgress.canJoin]).
  Future<void> joinPlan(Plan plan, {String? paymentRef});

  /// Signs the player up with a friend's invite code. Their welcome bonus is
  /// paid with the next goal they claim. Throws [ReferralException] if the
  /// code can't be used (see [Referrals.checkCode]).
  Future<void> useReferralCode(String code);

  /// Today's check-in bonus. Null if already checked in today.
  Future<WalletTransaction?> checkIn();

  /// Withdraws the whole balance to [upiId].
  Future<WalletTransaction> withdraw(String upiId);

  /// Forgets all progress (demo only).
  Future<void> reset();
}

/// DEMO ONLY: simulates installs, progress checks and payouts. Nothing talks
/// to the Play Store, a payment provider or a server. Progress is saved
/// through [onSave] so it survives restarts.
class DemoTaskRepository implements TaskRepository {
  DemoTaskRepository({
    String? savedJson,
    this.onSave,
    this.delay = const Duration(milliseconds: 900),
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random() {
    _progress = _withCode(_restore(savedJson) ?? sampleProgress(_clock()));
  }

  final void Function(String json)? onSave;

  /// Fake network delay, so loading states show. Zero in tests.
  final Duration delay;
  final DateTime Function() _clock;

  late PlayerProgress _progress;
  final StreamController<PlayerProgress> _changes =
      StreamController<PlayerProgress>.broadcast();
  final Random _random;

  /// Gives a player without an invite code their own. A server would make
  /// sure no two players share one.
  PlayerProgress _withCode(PlayerProgress p) => p.referrals.myCode.isNotEmpty
      ? p
      : p.withReferrals(
          p.referrals.copyWith(
            myCode: Referrals.newCode(_random),
            signedUpAt: p.referrals.signedUpAt ?? _clock(),
          ),
        );

  @override
  List<GameOffer> get games => demoGames;

  @override
  GameOffer? gameById(String id) {
    for (final game in games) {
      if (game.id == id) return game;
    }
    return null;
  }

  List<Plan> _plans = demoPlans;

  @override
  List<Plan> get plans => _plans;

  @override
  void setPlans(List<Plan> plans) => _plans = List.unmodifiable(plans);

  @override
  void setMembership(Membership membership) {
    final current = _progress.membership;
    if (current != null &&
        current.paymentRef == membership.paymentRef &&
        current.planId == membership.planId &&
        current.endsAt == membership.endsAt) {
      return;
    }
    _emit(_progress.withMembership(membership));
  }

  @override
  Plan? planById(String? id) {
    for (final plan in plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  @override
  PlayerProgress get progress => _progress;

  @override
  Stream<PlayerProgress> get changes => _changes.stream;

  @override
  DateTime now() => _clock();

  /// Only today's goal can be worked on; a server would check the same.
  void _ensureOpen(GameOffer game, GameGoal goal) {
    if (goal.kind == GoalKind.install) return;
    final status = _progress.statusOf(game, goal, _clock());
    if (status != GoalStatus.available && status != GoalStatus.inProgress) {
      throw StateError('${game.id}/${goal.id} is not open today: $status');
    }
  }

  void _emit(PlayerProgress next) {
    _progress = next;
    _changes.add(next);
    onSave?.call(jsonEncode(next.toJson()));
  }

  Future<void> _wait() => Future<void>.delayed(delay);

  String _newId() =>
      '${_clock().microsecondsSinceEpoch}-${_random.nextInt(1 << 20)}';

  @override
  Future<bool> start(GameOffer game, GameGoal goal) async {
    _ensureOpen(game, goal);
    await _wait();
    final current = _progress.goal(game, goal);
    _emit(
      _progress.withGoal(
        game,
        goal,
        goal.kind == GoalKind.install
            // Installing pays nothing, so it is done once detected.
            ? GoalProgress(started: true, value: goal.target, claimed: true)
            : current.copyWith(started: true),
      ),
    );
    return true;
  }

  @override
  Future<void> checkProgress(GameOffer game, GameGoal goal) async {
    _ensureOpen(game, goal);
    await _wait();
    final current = _progress.goal(game, goal);
    // Simulates the player getting about halfway each time they play.
    final step = max(1, (goal.target / 2).ceil());
    _emit(
      _progress.withGoal(
        game,
        goal,
        current.copyWith(
          started: true,
          value: min(goal.target, current.value + step),
        ),
      ),
    );
  }

  @override
  Future<WalletTransaction?> claim(GameOffer game, GameGoal goal) async {
    if (_progress.statusOf(game, goal, _clock()) != GoalStatus.completed) {
      return null;
    }
    await _wait();
    final now = _clock();
    final payout = _progress.payoutFor(goal, now);
    if (payout == 0) return null;
    final tx = WalletTransaction(
      id: _newId(),
      kind: TransactionKind.goalReward,
      title: goal.title,
      subtitle: game.name,
      amount: payout,
      createdAt: now,
    );
    var next = _progress
        .withGoal(
          game,
          goal,
          _progress
              .goal(game, goal)
              .copyWith(claimed: true, claimedAt: now, paid: payout),
        )
        .withTransaction(tx);
    final claimed = next.transactions.first;
    // A player who joined with a code gets their welcome bonus now.
    final referrals = next.referrals;
    if (referrals.awaitingWelcomeBonus) {
      next = next
          .withReferrals(referrals.copyWith(welcomeBonusPaid: true))
          .withTransaction(
            WalletTransaction(
              id: _newId(),
              kind: TransactionKind.referralBonus,
              title: referrals.usedCode!,
              subtitle: WalletTransaction.referralWelcome,
              amount: Referrals.welcomeBonus,
              createdAt: now,
            ),
          );
    }
    _emit(next);
    return claimed;
  }

  @override
  Future<void> useReferralCode(String code) async {
    final problem = _progress.referrals.checkCode(code, _clock());
    if (problem != null) throw ReferralException(problem);
    await _wait();
    // DEMO: any well-formed code is accepted. A server would check that the
    // code belongs to a real player, that the account is new, and that the
    // two players aren't the same person.
    _emit(
      _progress.withReferrals(
        _progress.referrals.copyWith(
          usedCode: Referrals.parse(code),
          usedCodeAt: _clock(),
        ),
      ),
    );
  }

  static const _demoNames = [
    'Priya',
    'Rahul',
    'Ananya',
    'Vikram',
    'Sneha',
    'Arjun',
    'Kavya',
    'Rohan',
  ];

  /// DEMO: a friend signs up with the player's code.
  Future<void> demoFriendJoins() async {
    await _wait();
    final r = _progress.referrals;
    final friend = ReferralFriend(
      id: _newId(),
      name: _demoNames[r.friends.length % _demoNames.length],
      joinedAt: _clock(),
    );
    _emit(_progress.withReferrals(r.copyWith(friends: [friend, ...r.friends])));
  }

  /// DEMO: [friendId] claims their first goal, which pays the player (within
  /// the monthly cap). Returns the reward, or null if nothing was paid.
  Future<WalletTransaction?> demoFriendFinishesGoal(String friendId) async {
    final r = _progress.referrals;
    final index = r.friends.indexWhere((f) => f.id == friendId);
    if (index < 0 || r.friends[index].qualified) return null;
    await _wait();
    final now = _clock();
    final reward = r.rewardFor(now);
    final friends = [...r.friends];
    friends[index] = friends[index].qualify(now, reward);
    var next = _progress.withReferrals(r.copyWith(friends: friends));
    if (reward > 0) {
      next = next.withTransaction(
        WalletTransaction(
          id: _newId(),
          kind: TransactionKind.referralBonus,
          title: friends[index].name,
          subtitle: WalletTransaction.referralFriend,
          amount: reward,
          createdAt: now,
        ),
      );
    }
    _emit(next);
    return reward > 0 ? next.transactions.first : null;
  }

  /// DEMO: the payment isn't checked; [paymentRef] (the UPI transaction ID)
  /// is only stored. A real server must confirm the money arrived, and that
  /// the ID hasn't been used before, and only then start the plan.
  @override
  Future<void> joinPlan(Plan plan, {String? paymentRef}) async {
    if (!_progress.canJoin(plan, _clock())) {
      throw StateError('Cannot move to ${plan.id} from the current plan.');
    }
    await _wait();
    _emit(
      _progress.withMembership(
        Membership.join(plan, _clock(), paymentRef: paymentRef),
      ),
    );
  }

  @override
  Future<WalletTransaction?> checkIn() async {
    final now = _clock();
    if (!_progress.canCheckIn(now)) return null;
    await _wait();
    final day = _progress.nextCheckInDay(now);
    final tx = WalletTransaction(
      id: _newId(),
      kind: TransactionKind.dailyBonus,
      title: '$day',
      amount: _progress.nextCheckInReward(now),
      createdAt: now,
    );
    _emit(_progress.withCheckIn(now).withTransaction(tx));
    return _progress.transactions.first;
  }

  @override
  Future<WalletTransaction> withdraw(String upiId) async {
    if (!_progress.canWithdraw) {
      throw StateError('Balance is below the withdrawal minimum.');
    }
    await _wait();
    final tx = WalletTransaction(
      id: _newId(),
      kind: TransactionKind.withdrawal,
      title: upiId,
      amount: -_progress.balance,
      createdAt: _clock(),
    );
    _emit(_progress.withTransaction(tx));
    return _progress.transactions.first;
  }

  @override
  Future<void> reset() async {
    _emit(_withCode(sampleProgress(_clock())));
  }

  PlayerProgress? _restore(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      return PlayerProgress.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Could not restore demo progress, starting fresh: $e');
      return null;
    }
  }

  /// The first game half done with some wallet history, so the demo doesn't
  /// open on empty screens: one goal claimed two days ago, one yesterday,
  /// and today's goal in progress. The player signed up two days ago, so an
  /// invite code can still be added.
  static PlayerProgress sampleProgress(DateTime now) {
    final game = demoGames.first;
    final yesterday = now.subtract(const Duration(days: 1));
    final twoDaysAgo = now.subtract(const Duration(days: 2));
    final play = game.goals[1];
    final levels = game.goals[2];
    final diamonds = game.goals[3];

    return PlayerProgress(referrals: Referrals(signedUpAt: twoDaysAgo))
        .withGoal(
          game,
          game.installGoal,
          const GoalProgress(started: true, value: 1, claimed: true),
        )
        .withGoal(
          game,
          play,
          GoalProgress(
            started: true,
            value: play.target,
            claimed: true,
            paid: play.reward,
            claimedAt: twoDaysAgo,
          ),
        )
        .withTransaction(
          WalletTransaction(
            id: 'sample-1',
            kind: TransactionKind.goalReward,
            title: play.title,
            subtitle: game.name,
            amount: play.reward,
            createdAt: twoDaysAgo,
          ),
        )
        .withGoal(
          game,
          levels,
          GoalProgress(
            started: true,
            value: levels.target,
            claimed: true,
            paid: levels.reward,
            claimedAt: yesterday,
          ),
        )
        .withTransaction(
          WalletTransaction(
            id: 'sample-2',
            kind: TransactionKind.goalReward,
            title: levels.title,
            subtitle: game.name,
            amount: levels.reward,
            createdAt: yesterday,
          ),
        )
        .withGoal(
          game,
          diamonds,
          const GoalProgress(started: true, value: 250),
        );
  }
}
