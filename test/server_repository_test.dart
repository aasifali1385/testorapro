import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/models/referral.dart';
import 'package:testora/app/data/repositories/server_task_repository.dart';
import 'package:testora/app/data/services/wallet_api.dart';

/// The database: what it holds is sent to whoever listens, like Firestore.
class FakeDatabase {
  final profile = StreamController<Map<String, dynamic>?>.broadcast();
  final goals = StreamController<List<Map<String, dynamic>>>.broadcast();
  final transactions = StreamController<List<Map<String, dynamic>>>.broadcast();
  final friends = StreamController<List<Map<String, dynamic>>>.broadcast();
  final started = <String>[];

  final played = StreamController<List<Map<String, dynamic>>>.broadcast();

  /// The games that were opened, each with its code.
  final opened = <String>[];
  bool canOpen = true;
  final followed = <String>[];

  Map<String, Map<String, dynamic>> games = {
    'dragon': {
      'name': 'Dragon Keep',
      'storeUrl':
          'https://play.google.com/store/apps/details?id=com.test.dragon',
      'goals': [
        {
          'id': 'play',
          'kind': 'playTime',
          'title': 'Play',
          'reward': 3,
          'target': 5,
        },
        {
          'id': 'levels',
          'kind': 'levels',
          'title': 'Levels',
          'reward': 5,
          'target': 3,
        },
      ],
    },
    'off': {'name': 'Switched off', 'active': false, 'goals': []},
    'broken': {'name': 'No goals', 'goals': []},
  };

  PlayerData get data => PlayerData(
    loadGames: () async => games,
    profile: (userId) {
      followed.add(userId);
      return profile.stream;
    },
    goals: (_) => goals.stream,
    transactions: (_) => transactions.stream,
    friends: (_) => friends.stream,
    markStarted: (userId, gameId, goalId) async =>
        started.add('$userId:$gameId/$goalId'),
    played: (_) => played.stream,
    openGame: (game, code) async {
      opened.add('${game.id} $code');
      return canOpen;
    },
  );
}

/// The wallet server: answers what the test tells it to.
class FakeApi implements WalletApi {
  final calls = <String>[];
  Map<String, dynamic> reply = {'ok': true};
  WalletFailure? failure;
  int signInFailures = 0;

  Future<Map<String, dynamic>> _answer(String call) async {
    calls.add(call);
    if (failure != null) throw failure!;
    return reply;
  }

  @override
  Future<Map<String, dynamic>> signIn() async {
    calls.add('signin');
    if (signInFailures > 0) {
      signInFailures--;
      throw const WalletFailure(WalletFailure.network);
    }
    return {
      'ok': true,
      'profile': {
        'myCode': 'ABC234',
        'signedUpAt': '2026-12-18T06:30:00+00:00',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> checkIn() => _answer('checkin');
  @override
  Future<Map<String, dynamic>> claim(String gameId, String goalId) =>
      _answer('claim $gameId/$goalId');
  @override
  Future<Map<String, dynamic>> useCode(String code) => _answer('useCode $code');
  @override
  Future<Map<String, dynamic>> withdraw(String upiId) =>
      _answer('withdraw $upiId');

  /// The day the server gives codes for.
  String day = '2026-12-20';

  @override
  Future<Map<String, dynamic>> play(String gameId) async {
    await _answer('play $gameId');
    return {'ok': true, 'code': 'CODE$day', 'day': day};
  }
}

Map<String, dynamic> entry(String id, String kind, int amount, DateTime at) => {
  'id': id,
  'kind': kind,
  'title': 'Play',
  'subtitle': 'Dragon Keep',
  'amount': amount,
  'balanceAfter': amount,
  'createdAt': at.toUtc().toIso8601String(),
};

void main() {
  final now = DateTime(2026, 12, 20, 12);
  late FakeDatabase db;
  late FakeApi api;
  late ServerTaskRepository repository;

  /// Lets stream events and finished futures arrive.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() async {
    db = FakeDatabase();
    api = FakeApi();
    repository = ServerTaskRepository(
      data: db.data,
      api: api,
      clock: () => now,
    );
    await repository.loadGames();
    repository.followUser('u1');
    await settle();
  });

  tearDown(() => repository.dispose());

  GameOffer game() => repository.gameById('dragon')!;
  GameGoal goal(String id) => game().goals.firstWhere((g) => g.id == id);

  /// The game told the server that it was opened.
  Future<void> gameReports() async {
    db.played.add([
      {'id': 'dragon', 'gameId': 'dragon', 'lastOpenedAt': now},
    ]);
    await settle();
  }

  /// The player installed the game and reached the first goal's target.
  Future<void> readyToClaim() async {
    await gameReports();
    db.goals.add([
      {'gameId': 'dragon', 'goalId': 'play', 'started': true, 'value': 5},
    ]);
    await settle();
  }

  test('loads the usable games and leaves bad entries out', () {
    expect(repository.games.map((g) => g.id), ['dragon']);
    expect(
      game().storeUrl,
      'https://play.google.com/store/apps/details?id=com.test.dragon',
    );
    // Installing isn't saved with the game: the app adds that step.
    expect(game().goals.first.kind, GoalKind.install);
    expect(game().rewardGoalCount, 2);
  });

  test('without a store link "Install" searches the Play Store', () {
    final offer = GameOffer.fromServer('g', {
      ...db.games['dragon']!,
      'storeUrl': ' ',
    })!;
    expect(
      offer.storeUrl,
      'https://play.google.com/store/search?q=Dragon+Keep&c=apps',
    );
  });

  test('signing in makes the profile and shows the invite code', () {
    expect(api.calls, ['signin']);
    expect(repository.progress.referrals.myCode, 'ABC234');
    expect(repository.progress.balance, 0);
  });

  test('the goals open once the game itself has reported in', () async {
    expect(await repository.start(game(), game().installGoal), isTrue);
    expect(db.opened, ['dragon CODE2026-12-20']);
    // Sent to the game or its store page, which one isn't known: a game that
    // only has a code isn't installed yet.
    db.played.add([
      {'id': 'dragon', 'gameId': 'dragon', 'code': 'CODE2026-12-20'},
    ]);
    await settle();
    expect(repository.progress.isInstalled(game()), isFalse);
    expect(
      repository.progress.statusOf(game(), goal('play'), now),
      GoalStatus.locked,
    );

    await gameReports();
    expect(repository.progress.isInstalled(game()), isTrue);
    expect(
      repository.progress.statusOf(game(), goal('play'), now),
      GoalStatus.available,
    );

    // It belongs to the player, not to the phone.
    repository.followUser('u2');
    expect(repository.progress.isInstalled(game()), isFalse);
  });

  test('progress in a game means that it is installed', () async {
    db.goals.add([
      {'gameId': 'dragon', 'goalId': 'play', 'started': true, 'value': 1},
    ]);
    await settle();
    expect(repository.progress.isInstalled(game()), isTrue);
  });

  test('one code a day opens a game, fetched before the tap', () async {
    api.calls.clear();
    await repository.prepare(game());
    expect(api.calls, ['play dragon']);
    await repository.start(game(), game().installGoal);
    await repository.start(game(), game().installGoal);
    expect(api.calls, ['play dragon'], reason: 'the code is kept');

    // A code of another day is not used again.
    repository.followUser('u2');
    await settle();
    api
      ..calls.clear()
      ..day = '2026-12-19';
    await repository.prepare(game());
    api.day = '2026-12-20';
    await repository.start(game(), game().installGoal);
    expect(api.calls.where((c) => c == 'play dragon'), hasLength(2));
    expect(db.opened.last, 'dragon CODE2026-12-20');
  });

  test('a game can be installed when the server gives no code', () async {
    api.failure = const WalletFailure('unknown_action');
    expect(await repository.start(game(), game().installGoal), isTrue);
    expect(db.opened, ['dragon null'], reason: 'opens the store page');

    // Once it is installed, playing without a code would not count.
    await gameReports();
    await expectLater(
      repository.start(game(), game().installGoal),
      throwsA(isA<WalletFailure>()),
    );
    expect(db.opened, hasLength(1));
  });

  test('without a code or an app to open nothing is started', () async {
    await gameReports();
    api.failure = const WalletFailure(WalletFailure.network);
    await expectLater(
      repository.start(game(), goal('play')),
      throwsA(isA<WalletFailure>()),
    );
    expect(db.opened, isEmpty);

    api.failure = null;
    db.canOpen = false;
    expect(await repository.start(game(), goal('play')), isFalse);
    expect(db.started, isEmpty);
  });

  test('starting a goal is saved and shown at once', () async {
    await gameReports();

    await repository.start(game(), goal('play'));
    expect(
      repository.progress.statusOf(game(), goal('play'), now),
      GoalStatus.inProgress,
    );
    // The app can't complete a goal: only the server's tracking can.
    await repository.checkProgress(game(), goal('play'));
    expect(repository.progress.progressOf(game(), goal('play')), 0);
    expect(await repository.claim(game(), goal('play')), isNull);
    expect(db.opened, ['dragon CODE2026-12-20']);
    expect(api.calls, ['signin', 'play dragon']);
  });

  test('progress and the wallet follow the database', () async {
    await readyToClaim();
    expect(
      repository.progress.statusOf(game(), goal('play'), now),
      GoalStatus.completed,
    );

    db.transactions.add([
      entry('a', 'dailyBonus', 1, now.subtract(const Duration(days: 1))),
      entry('b', 'goalReward', 3, now),
      {'id': 'bad', 'kind': 'somethingNew', 'amount': 99},
    ]);
    db.profile.add({
      'myCode': 'ABC234',
      'checkInStreak': 4,
      'lastCheckIn': now,
    });
    db.friends.add([
      {
        'id': 'f1',
        'name': 'Bala',
        'joinedAt': now,
        'reward': 10,
        'qualifiedAt': now,
      },
    ]);
    await settle();

    final p = repository.progress;
    expect(p.balance, 4);
    expect(p.transactions.map((t) => t.id), ['b', 'a']);
    expect(p.streakOn(now), 4);
    expect(p.canCheckIn(now), isFalse);
    expect(p.referrals.friends.single.name, 'Bala');
    expect(p.referrals.earned, 10);
  });

  test('a claim is paid by the server and shown before the database', () async {
    await readyToClaim();
    api.reply = {
      'ok': true,
      'transactions': [
        entry('goal_dragon__play', 'goalReward', 3, now),
        entry(
          'welcome',
          'referralBonus',
          5,
          now.add(const Duration(milliseconds: 1)),
        ),
      ],
      'goal': {
        'gameId': 'dragon',
        'goalId': 'play',
        'claimed': true,
        'claimedAt': now.toUtc().toIso8601String(),
        'paid': 3,
      },
      'profile': {'welcomeBonusPaid': true, 'balance': 8},
    };

    final paid = await repository.claim(game(), goal('play'));
    expect(api.calls.last, 'claim dragon/play');
    expect(paid!.amount, 3);
    expect(repository.progress.balance, 8);
    expect(
      repository.progress.statusOf(game(), goal('play'), now),
      GoalStatus.claimed,
    );
    // One goal a day in each game.
    expect(
      repository.progress.statusOf(game(), goal('levels'), now),
      GoalStatus.tomorrow,
    );

    // An older picture from the database doesn't take the claim away again,
    // and the same entry arriving from the database isn't counted twice.
    await readyToClaim();
    expect(repository.progress.balance, 8);
    db.transactions.add([entry('goal_dragon__play', 'goalReward', 3, now)]);
    await settle();
    expect(repository.progress.balance, 8);
  });

  test('a claim the server refuses pays nothing', () async {
    await readyToClaim();
    api.failure = const WalletFailure('limit_reached');
    expect(await repository.claim(game(), goal('play')), isNull);
    expect(repository.progress.balance, 0);

    api.failure = const WalletFailure(WalletFailure.network);
    expect(
      () => repository.claim(game(), goal('play')),
      throwsA(isA<WalletFailure>()),
    );
  });

  test('check-in returns the bonus, or nothing when already done', () async {
    api.reply = {
      'ok': true,
      'transactions': [entry('checkin_20261220', 'dailyBonus', 1, now)],
      'profile': {
        'checkInStreak': 1,
        'lastCheckIn': now.toUtc().toIso8601String(),
      },
    };
    expect((await repository.checkIn())!.amount, 1);
    expect(repository.progress.todayCheckInDay(now), 1);
    // Already checked in today: the server isn't asked again.
    expect(await repository.checkIn(), isNull);
    expect(api.calls.where((c) => c == 'checkin'), hasLength(1));
  });

  test('invite codes: the server has the last word', () async {
    expect(
      () => repository.useReferralCode('ABC234'),
      throwsA(
        isA<ReferralException>().having(
          (e) => e.problem,
          'problem',
          CodeProblem.own,
        ),
      ),
    );
    api.failure = const WalletFailure('invalid');
    await expectLater(
      repository.useReferralCode('XYZ789'),
      throwsA(
        isA<ReferralException>().having(
          (e) => e.problem,
          'problem',
          CodeProblem.invalid,
        ),
      ),
    );
    api
      ..failure = null
      ..reply = {
        'ok': true,
        'profile': {
          'usedCode': 'XYZ789',
          'usedCodeAt': now.toUtc().toIso8601String(),
        },
      };
    await repository.useReferralCode('https://x.test/invite?ref=xyz789');
    expect(api.calls.last, 'useCode XYZ789');
    expect(repository.progress.referrals.awaitingWelcomeBonus, isTrue);
  });

  test('withdrawing needs the minimum and empties the wallet', () async {
    expect(() => repository.withdraw('a@upi'), throwsStateError);
    db.transactions.add([entry('b', 'goalReward', 45, now)]);
    await settle();
    api.reply = {
      'ok': true,
      'transactions': [
        entry(
          'withdrawal_w1',
          'withdrawal',
          -45,
          now.add(const Duration(minutes: 1)),
        ),
      ],
    };
    final out = await repository.withdraw('a@upi');
    expect(out.amount, -45);
    expect(repository.progress.balance, 0);
  });

  test(
    'a failed sign-in on the server is tried again by the next action',
    () async {
      api = FakeApi()..signInFailures = 1;
      repository.dispose();
      repository = ServerTaskRepository(
        data: db.data,
        api: api,
        clock: () => now,
      );
      repository.followUser('u1');
      await settle();
      expect(repository.progress.referrals.myCode, '');

      api.reply = {
        'ok': true,
        'transactions': [entry('checkin_20261220', 'dailyBonus', 1, now)],
      };
      await repository.checkIn();
      expect(api.calls, ['signin', 'signin', 'checkin']);
      expect(repository.progress.referrals.myCode, 'ABC234');
    },
  );

  test('signing out forgets the player', () async {
    db.transactions.add([entry('b', 'goalReward', 45, now)]);
    await settle();
    repository.followUser(null);
    expect(repository.progress.balance, 0);
    expect(repository.progress.referrals.myCode, '');
    expect(() => repository.checkIn(), throwsA(isA<WalletFailure>()));

    repository.followUser('u2');
    await settle();
    expect(db.followed, ['u1', 'u2']);
  });
}
