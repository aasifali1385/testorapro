import 'dart:async';

import 'package:flutter/foundation.dart';

import '../default_plans.dart';
import '../models/game_offer.dart';
import '../models/plan.dart';
import '../models/player_progress.dart';
import '../models/referral.dart';
import '../models/wallet_transaction.dart';
import '../services/wallet_api.dart';
import 'task_repository.dart';

/// Where the saved games and a player's saved data come from: Firestore in
/// the app (see `FirestoreData`), fakes in tests. Each entry of a list has
/// its `id`.
class PlayerData {
  const PlayerData({
    required this.loadGames,
    required this.profile,
    required this.goals,
    required this.transactions,
    required this.friends,
    required this.played,
    required this.markStarted,
    required this.openGame,
  });

  /// The games on offer, by ID, in the order to show them.
  final Future<Map<String, Map<String, dynamic>>> Function() loadGames;

  /// A user's profile each time it changes; null until the server made it.
  final Stream<Map<String, dynamic>?> Function(String userId) profile;
  final Stream<List<Map<String, dynamic>>> Function(String userId) goals;
  final Stream<List<Map<String, dynamic>>> Function(String userId) transactions;
  final Stream<List<Map<String, dynamic>>> Function(String userId) friends;

  /// Notes that the user started a goal.
  final Future<void> Function(String userId, String gameId, String goalId)
  markStarted;

  /// The games the user was sent to, with `lastOpenedAt` once the game itself
  /// has told the server that it was opened.
  final Stream<List<Map<String, dynamic>>> Function(String userId) played;

  /// Opens the game with today's code, or its store page (see
  /// `GameLauncher.open`). False when neither worked.
  final Future<bool> Function(GameOffer game, String? code) openGame;
}

/// Games and progress are read from the database, and
/// everything that moves money is done by the server through [api]. The app
/// never decides a balance.
class ServerTaskRepository implements TaskRepository {
  ServerTaskRepository({
    required this.data,
    required this.api,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PlayerData data;
  final WalletApi api;
  final DateTime Function() _clock;

  static const _timeout = Duration(seconds: 15);

  final StreamController<PlayerProgress> _changes =
      StreamController<PlayerProgress>.broadcast();
  final List<StreamSubscription<Object?>> _following = [];

  List<GameOffer> _games = const [];

  /// The built-in plans, until the server's list arrives.
  List<Plan> _plans = defaultPlans;

  String? _userId;
  Future<void>? _profileMade;
  Membership? _membership;
  PlayerProgress _progress = const PlayerProgress();

  // What the database last sent.
  Map<String, dynamic> _profile = const {};
  Map<String, Map<String, dynamic>> _goals = const {};
  Map<String, Map<String, dynamic>> _transactions = const {};
  List<Map<String, dynamic>> _friends = const [];
  Set<String> _opened = const {};

  /// Today's codes to open games with, by game ID.
  final Map<String, ({String code, String day})> _playCodes = {};

  // What the server just answered, shown until the database sends the same.
  final Map<String, dynamic> _newProfile = {};
  final Map<String, Map<String, dynamic>> _newGoals = {};
  final Map<String, Map<String, dynamic>> _newTransactions = {};

  // ---- Games and plans ----

  @override
  List<GameOffer> get games => _games;

  @override
  GameOffer? gameById(String id) {
    for (final game in _games) {
      if (game.id == id) return game;
    }
    return null;
  }

  /// Loads the games on offer. Keeps the ones already loaded when the
  /// database can't be reached in time.
  Future<void> loadGames({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      final documents = await data.loadGames().timeout(timeout);
      _games = List.unmodifiable([
        for (final entry in documents.entries)
          ?GameOffer.fromServer(entry.key, entry.value),
      ]);
      _rebuild();
    } catch (e) {
      debugPrint('Loading the games failed: $e');
    }
  }

  @override
  List<Plan> get plans => _plans;

  @override
  Plan? planById(String? id) {
    for (final plan in _plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  @override
  void setPlans(List<Plan> plans) => _plans = List.unmodifiable(plans);

  @override
  void setMembership(Membership membership) {
    _membership = membership;
    _rebuild();
  }

  // ---- The signed-in player ----

  /// Shows the saved data of [userId] from now on; null (signed out) shows
  /// an empty player.
  void followUser(String? userId) {
    if (userId == _userId) return;
    for (final subscription in _following) {
      subscription.cancel();
    }
    _following.clear();
    _userId = userId;
    _profileMade = null;
    _membership = null;
    _profile = const {};
    _goals = const {};
    _transactions = const {};
    _friends = const [];
    _opened = const {};
    _playCodes.clear();
    _newProfile.clear();
    _newGoals.clear();
    _newTransactions.clear();
    _rebuild();
    if (userId == null) return;

    void failed(Object e) => debugPrint('Watching the player failed: $e');
    _following.addAll([
      data.profile(userId).listen((profile) {
        _profile = profile ?? const {};
        _rebuild();
      }, onError: failed),
      data.goals(userId).listen((goals) {
        _goals = {
          for (final g in goals)
            if (g['gameId'] is String && g['goalId'] is String)
              _key(g['gameId'] as String, g['goalId'] as String): g,
        };
        _rebuild();
      }, onError: failed),
      data.transactions(userId).listen((transactions) {
        _transactions = {
          for (final t in transactions)
            if (t['id'] is String) t['id'] as String: t,
        };
        _rebuild();
      }, onError: failed),
      data.friends(userId).listen((friends) {
        _friends = friends;
        _rebuild();
      }, onError: failed),
      data.played(userId).listen((games) {
        _opened = {
          for (final g in games)
            if (g['gameId'] is String && g['lastOpenedAt'] != null)
              g['gameId'] as String,
        };
        _rebuild();
      }, onError: failed),
    ]);
    _makeProfile().catchError(
      (Object e) => debugPrint('Sign-in on the server failed: $e'),
    );
    if (_games.isEmpty) unawaited(loadGames());
  }

  /// The server makes the profile (invite code, zero balance) on the first
  /// sign-in. Tried again by the next action if it failed.
  Future<void> _makeProfile() {
    final userId = _userId;
    return _profileMade ??= api
        .signIn()
        .then((reply) {
          if (userId == _userId) _show(reply);
        })
        .catchError((Object e) {
          _profileMade = null;
          throw e;
        });
  }

  /// Runs a wallet action for the signed-in player and shows its result.
  Future<Map<String, dynamic>> _ask(
    Future<Map<String, dynamic>> Function() action,
  ) async {
    final userId = _userId;
    if (userId == null) throw const WalletFailure(WalletFailure.notSignedIn);
    await _makeProfile();
    final reply = await action();
    if (userId == _userId) _show(reply);
    return reply;
  }

  /// Takes over what the server answered, without waiting for the database
  /// to send it.
  void _show(Map<String, dynamic> reply) {
    final profile = reply['profile'];
    if (profile is Map) _newProfile.addAll(Map<String, dynamic>.from(profile));
    final goal = reply['goal'];
    if (goal is Map && goal['gameId'] is String && goal['goalId'] is String) {
      (_newGoals[_key(goal['gameId'] as String, goal['goalId'] as String)] ??=
              {})
          .addAll(Map<String, dynamic>.from(goal));
    }
    final transactions = reply['transactions'];
    for (final t in transactions is List ? transactions : const []) {
      if (t is Map && t['id'] is String) {
        _newTransactions[t['id'] as String] = Map<String, dynamic>.from(t);
      }
    }
    _rebuild();
  }

  static String _key(String gameId, String goalId) => '$gameId/$goalId';

  /// [saved] with the values of [fresh] on top. Values the database has
  /// caught up with are dropped from [fresh].
  static Map<String, dynamic> _merged(
    Map<String, dynamic> saved,
    Map<String, dynamic> fresh,
  ) {
    fresh.removeWhere((key, value) => _same(saved[key], value));
    return fresh.isEmpty ? saved : {...saved, ...fresh};
  }

  static bool _same(Object? a, Object? b) {
    if (a is DateTime || b is DateTime) {
      final x = _time(a), y = _time(b);
      return x != null && y != null && x.isAtSameMomentAs(y);
    }
    return a == b;
  }

  /// Puts everything known together and tells the listeners.
  void _rebuild() {
    final profile = _merged(_profile, _newProfile);

    _newGoals.removeWhere((key, fresh) {
      _merged(_goals[key] ?? const {}, fresh);
      return fresh.isEmpty;
    });
    final goals = <String, GoalProgress>{};
    for (final game in _games) {
      for (final goal in game.goals) {
        if (goal.kind == GoalKind.install) {
          // Installing pays nothing, so it is done once the game was opened,
          // or when there is progress in it already.
          if (_opened.contains(game.id) || _hasProgress(game)) {
            goals[PlayerProgress.keyOf(game, goal)] = GoalProgress(
              started: true,
              value: goal.target,
              claimed: true,
            );
          }
          continue;
        }
        final key = _key(game.id, goal.id);
        final saved = {...?_goals[key], ...?_newGoals[key]};
        if (saved.isEmpty) continue;
        goals[PlayerProgress.keyOf(game, goal)] = GoalProgress(
          started: saved['started'] == true || saved['claimed'] == true,
          value: _whole(saved['value']) ?? 0,
          claimed: saved['claimed'] == true,
          claimedAt: _time(saved['claimedAt']),
          paid: _whole(saved['paid']),
        );
      }
    }

    _newTransactions.removeWhere((id, _) => _transactions.containsKey(id));
    final transactions = [
      for (final t in {..._transactions, ..._newTransactions}.entries)
        ?_transaction(t.key, t.value),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final friends = [for (final f in _friends) ?_friend(f)]
      ..sort((a, b) => b.joinedAt.compareTo(a.joinedAt));
    final myCode = profile['myCode'];
    final usedCode = profile['usedCode'];

    _progress = PlayerProgress(
      goals: goals,
      transactions: transactions,
      checkInStreak: _whole(profile['checkInStreak']) ?? 0,
      lastCheckIn: _time(profile['lastCheckIn']),
      membership: _membership,
      referrals: Referrals(
        myCode: myCode is String ? myCode : '',
        signedUpAt: _time(profile['signedUpAt']),
        usedCode: usedCode is String ? usedCode : null,
        usedCodeAt: _time(profile['usedCodeAt']),
        welcomeBonusPaid: profile['welcomeBonusPaid'] == true,
        friends: friends,
      ),
    );
    _changes.add(_progress);
  }

  bool _hasProgress(GameOffer game) => game.rewardGoals.any((goal) {
    final saved = _goals[_key(game.id, goal.id)];
    return saved?['claimed'] == true || (_whole(saved?['value']) ?? 0) > 0;
  });

  static WalletTransaction? _transaction(String id, Map<String, dynamic> t) {
    final kind = TransactionKind.values.asNameMap()[t['kind']];
    final amount = _whole(t['amount']);
    final createdAt = _time(t['createdAt']);
    if (kind == null || amount == null || createdAt == null) return null;
    final title = t['title'];
    final subtitle = t['subtitle'];
    return WalletTransaction(
      id: id,
      kind: kind,
      title: title is String ? title : '',
      subtitle: subtitle is String ? subtitle : '',
      amount: amount,
      createdAt: createdAt,
      balanceAfter: _whole(t['balanceAfter']),
    );
  }

  static ReferralFriend? _friend(Map<String, dynamic> f) {
    final id = f['id'];
    final joinedAt = _time(f['joinedAt']);
    if (id is! String || joinedAt == null) return null;
    final name = f['name'];
    return ReferralFriend(
      id: id,
      name: name is String && name.isNotEmpty ? name : 'Player',
      joinedAt: joinedAt,
      qualifiedAt: _time(f['qualifiedAt']),
      reward: _whole(f['reward']) ?? 0,
    );
  }

  WalletTransaction? _entryOf(
    Map<String, dynamic> reply,
    TransactionKind kind,
  ) {
    final sent = reply['transactions'];
    final ids = {
      for (final t in sent is List ? sent : const [])
        if (t is Map && t['kind'] == kind.name) t['id'],
    };
    for (final t in _progress.transactions) {
      if (ids.contains(t.id)) return t;
    }
    return null;
  }

  @override
  PlayerProgress get progress => _progress;

  @override
  Stream<PlayerProgress> get changes => _changes.stream;

  @override
  DateTime now() => _clock();

  // ---- Actions ----

  void _ensureOpen(GameOffer game, GameGoal goal) {
    final status = _progress.statusOf(game, goal, _clock());
    if (status != GoalStatus.available && status != GoalStatus.inProgress) {
      throw StateError('${game.id}/${goal.id} is not open today: $status');
    }
  }

  @override
  Future<void> prepare(GameOffer game) async {
    if (_userId != null) await _playCode(game);
  }

  /// Today's code to open [game] with. Null for a game without a Play Store
  /// link, which can only be searched for.
  Future<String?> _playCode(GameOffer game) async {
    if (game.appId == null) return null;
    final known = _playCodes[game.id];
    if (known != null && known.day == _indianDay(_clock())) return known.code;
    final userId = _userId;
    final reply = await _ask(() => api.play(game.id));
    final code = reply['code'], day = reply['day'];
    if (code is! String || day is! String) {
      throw const WalletFailure(WalletFailure.server);
    }
    if (userId == _userId) _playCodes[game.id] = (code: code, day: day);
    return code;
  }

  /// The server's day, "2026-12-20": codes last until midnight in India.
  static String _indianDay(DateTime now) => now
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30))
      .toIso8601String()
      .substring(0, 10);

  /// Whether the game is installed is not known here. The game tells the
  /// server when it opens, and the database sends that here.
  @override
  Future<bool> start(GameOffer game, GameGoal goal) async {
    final install = goal.kind == GoalKind.install;
    if (!install) _ensureOpen(game, goal);
    String? code;
    try {
      code = await _playCode(game);
    } on WalletFailure catch (e) {
      // The store needs no code, so a new player can still install the game.
      if (!install || _progress.isInstalled(game)) rethrow;
      debugPrint('No code for ${game.id}, opening the store: $e');
    }
    if (!await data.openGame(game, code)) return false;
    if (install) return true;
    final userId = _userId;
    if (userId == null) throw const WalletFailure(WalletFailure.notSignedIn);
    await data.markStarted(userId, game.id, goal.id).timeout(_timeout);
    if (userId != _userId) return true;
    _show({
      'goal': {'gameId': game.id, 'goalId': goal.id, 'started': true},
    });
    return true;
  }

  /// The game tells the server how far the player is, and the database sends
  /// it here as soon as it changes, so there is nothing to ask for.
  @override
  Future<void> checkProgress(GameOffer game, GameGoal goal) async {
    _ensureOpen(game, goal);
  }

  /// Why the server won't pay a goal that looked complete here: someone else
  /// (another device) got there first, or the day changed.
  static const _notClaimable = {
    'already_claimed',
    'not_open',
    'tomorrow',
    'not_completed',
    'limit_reached',
  };

  @override
  Future<WalletTransaction?> claim(GameOffer game, GameGoal goal) async {
    if (_progress.statusOf(game, goal, _clock()) != GoalStatus.completed) {
      return null;
    }
    try {
      final reply = await _ask(() => api.claim(game.id, goal.id));
      return _entryOf(reply, TransactionKind.goalReward);
    } on WalletFailure catch (e) {
      if (_notClaimable.contains(e.code)) return null;
      rethrow;
    }
  }

  /// The server starts the plan when the payment arrives, and the database
  /// sends it here (see `PlanSync`). This only shows it a moment sooner.
  @override
  Future<void> joinPlan(Plan plan, {String? paymentRef}) async {
    setMembership(Membership.join(plan, _clock(), paymentRef: paymentRef));
  }

  static const _codeProblems = {
    'invalid': CodeProblem.invalid,
    'own': CodeProblem.own,
    'already_used': CodeProblem.alreadyUsed,
    'too_late': CodeProblem.tooLate,
  };

  @override
  Future<void> useReferralCode(String code) async {
    final problem = _progress.referrals.checkCode(code, _clock());
    if (problem != null) throw ReferralException(problem);
    try {
      await _ask(() => api.useCode(Referrals.parse(code)!));
    } on WalletFailure catch (e) {
      final refused = _codeProblems[e.code];
      if (refused != null) throw ReferralException(refused);
      rethrow;
    }
  }

  @override
  Future<WalletTransaction?> checkIn() async {
    if (!_progress.canCheckIn(_clock())) return null;
    try {
      final reply = await _ask(api.checkIn);
      return _entryOf(reply, TransactionKind.dailyBonus);
    } on WalletFailure catch (e) {
      if (e.code == 'already_checked_in') return null;
      rethrow;
    }
  }

  @override
  Future<WalletTransaction> withdraw(String upiId) async {
    if (!_progress.canWithdraw) {
      throw StateError('Balance is below the withdrawal minimum.');
    }
    final reply = await _ask(() => api.withdraw(upiId));
    final entry = _entryOf(reply, TransactionKind.withdrawal);
    if (entry == null) throw const WalletFailure(WalletFailure.server);
    return entry;
  }

  void dispose() {
    for (final subscription in _following) {
      subscription.cancel();
    }
    _changes.close();
  }
}

int? _whole(Object? value) =>
    value is num && value == value.roundToDouble() ? value.toInt() : null;

/// A time from the database, or text from the server such as
/// "2026-12-20T06:30:00+00:00".
DateTime? _time(Object? value) => switch (value) {
  DateTime() => value.toLocal(),
  String() => DateTime.tryParse(value)?.toLocal(),
  _ => null,
};
