import 'dart:async';
import 'dart:math';

import 'package:testora/app/data/default_plans.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/models/plan.dart';
import 'package:testora/app/data/models/player_progress.dart';
import 'package:testora/app/data/models/referral.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/data/repositories/task_repository.dart';

import 'test_games.dart';

/// Changes to a player's progress. In the app the server makes them.
extension EditProgress on PlayerProgress {
  PlayerProgress _copy({
    Map<String, GoalProgress>? goals,
    List<WalletTransaction>? transactions,
    int? checkInStreak,
    DateTime? lastCheckIn,
    Membership? membership,
    Referrals? referrals,
  }) => PlayerProgress(
    goals: goals ?? this.goals,
    transactions: transactions ?? this.transactions,
    checkInStreak: checkInStreak ?? this.checkInStreak,
    lastCheckIn: lastCheckIn ?? this.lastCheckIn,
    membership: membership ?? this.membership,
    referrals: referrals ?? this.referrals,
  );

  PlayerProgress withGoal(GameOffer game, GameGoal g, GoalProgress value) =>
      _copy(goals: {...goals, PlayerProgress.keyOf(game, g): value});

  PlayerProgress withMembership(Membership value) => _copy(membership: value);

  PlayerProgress withReferrals(Referrals value) => _copy(referrals: value);

  PlayerProgress withCheckIn(DateTime now) =>
      _copy(checkInStreak: streakOn(now) + 1, lastCheckIn: now);

  /// Adds [t] with its running balance filled in.
  PlayerProgress withTransaction(WalletTransaction t) => _copy(
    transactions: [
      WalletTransaction(
        id: t.id,
        kind: t.kind,
        title: t.title,
        subtitle: t.subtitle,
        amount: t.amount,
        createdAt: t.createdAt,
        balanceAfter: balance + t.amount,
      ),
      ...transactions,
    ],
  );
}

extension EditGoal on GoalProgress {
  GoalProgress copyWith({
    bool? started,
    int? value,
    bool? claimed,
    DateTime? claimedAt,
    int? paid,
  }) => GoalProgress(
    started: started ?? this.started,
    value: value ?? this.value,
    claimed: claimed ?? this.claimed,
    claimedAt: claimedAt ?? this.claimedAt,
    paid: paid ?? this.paid,
  );
}

extension EditReferrals on Referrals {
  Referrals copyWith({
    String? usedCode,
    DateTime? usedCodeAt,
    bool? welcomeBonusPaid,
    List<ReferralFriend>? friends,
  }) => Referrals(
    myCode: myCode,
    signedUpAt: signedUpAt,
    usedCode: usedCode ?? this.usedCode,
    usedCodeAt: usedCodeAt ?? this.usedCodeAt,
    welcomeBonusPaid: welcomeBonusPaid ?? this.welcomeBonusPaid,
    friends: friends ?? this.friends,
  );
}

/// Stands in for the server in tests: playing, paying and claiming happen at
/// once, on made-up games.
class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({PlayerProgress? progress, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _progress = progress ?? sampleProgress(_clock());
  }

  final DateTime Function() _clock;

  late PlayerProgress _progress;
  final StreamController<PlayerProgress> _changes =
      StreamController<PlayerProgress>.broadcast();
  @override
  List<GameOffer> get games => testGames;

  @override
  GameOffer? gameById(String id) {
    for (final game in games) {
      if (game.id == id) return game;
    }
    return null;
  }

  List<Plan> _plans = defaultPlans;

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
  }

  int _ids = 0;
  String _newId() => 'entry-${++_ids}';

  @override
  Future<void> prepare(GameOffer game) async {}

  @override
  Future<bool> start(GameOffer game, GameGoal goal) async {
    _ensureOpen(game, goal);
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
    _emit(
      _progress.withReferrals(
        _progress.referrals.copyWith(
          usedCode: Referrals.parse(code),
          usedCodeAt: _clock(),
        ),
      ),
    );
  }

  /// The server says the invited friends changed.
  void setFriends(List<ReferralFriend> friends) => _emit(
    _progress.withReferrals(_progress.referrals.copyWith(friends: friends)),
  );

  @override
  Future<void> joinPlan(Plan plan, {String? paymentRef}) async {
    if (!_progress.canJoin(plan, _clock())) {
      throw StateError('Cannot move to ${plan.id} from the current plan.');
    }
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

  /// The first game half done: one goal claimed two days ago, one yesterday,
  /// and today's goal in progress. The player signed up two days ago, so an
  /// invite code can still be added.
  static PlayerProgress sampleProgress(DateTime now) {
    final game = testGames.first;
    final yesterday = now.subtract(const Duration(days: 1));
    final twoDaysAgo = now.subtract(const Duration(days: 2));
    final play = game.goals[1];
    final levels = game.goals[2];
    final diamonds = game.goals[3];

    return PlayerProgress(
          referrals: Referrals(myCode: 'TEST22', signedUpAt: twoDaysAgo),
        )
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
