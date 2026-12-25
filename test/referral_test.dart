import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/core/utils/invite_link.dart';
import 'package:testora/app/data/models/game_offer.dart';
import 'package:testora/app/data/models/referral.dart';
import 'package:testora/app/data/models/wallet_transaction.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/modules/refer/bindings/refer_binding.dart';
import 'package:testora/app/modules/refer/views/refer_view.dart';
import 'package:testora/app/routes/app_pages.dart';

import 'support/fake_task_repository.dart';
import 'support/test_games.dart';

void main() {
  group('invite codes', () {
    test('are read from a code, a web link or an app link', () {
      expect(Referrals.parse(' abc234 '), 'ABC234');
      expect(Referrals.parse(InviteLink.web('ABC234')), 'ABC234');
      expect(Referrals.parse(InviteLink.app('ABC234')), 'ABC234');
      expect(Referrals.parse('/invite?ref=abc234'), 'ABC234');
      expect(
        Referrals.parse('Sign up with my code: https://x.in/invite?ref=ABC234'),
        'ABC234',
      );
    });

    test('reject anything else', () {
      expect(Referrals.parse(null), isNull);
      expect(Referrals.parse(''), isNull);
      expect(Referrals.parse('ABC23'), isNull, reason: 'too short');
      expect(Referrals.parse('ABC2340'), isNull, reason: 'too long');
      expect(Referrals.parse('ABCD10'), isNull, reason: '1 and 0 are unused');
      expect(Referrals.parse('https://x.in/?ref='), isNull);
    });
  });

  group('referrals', () {
    late DateTime now;
    late FakeTaskRepository repo;
    final game = testGames.firstWhere((g) => g.id == 'word-garden');

    setUp(() {
      now = DateTime(2026, 12, 18, 10);
      repo = FakeTaskRepository(clock: () => now);
    });

    Referrals r() => repo.progress.referrals;

    Future<void> claimAGoal() async {
      await repo.start(game, game.installGoal);
      final goal = repo.progress.currentGoal(game)!;
      while (repo.progress.statusOf(game, goal, now) != GoalStatus.completed) {
        await repo.checkProgress(game, goal);
      }
      expect(await repo.claim(game, goal), isNotNull);
    }

    Future<CodeProblem?> use(String code) async {
      try {
        await repo.useReferralCode(code);
        return null;
      } on ReferralException catch (e) {
        return e.problem;
      }
    }

    test('a code is checked before it is used', () async {
      expect(await use('nope'), CodeProblem.invalid);
      expect(await use(r().myCode), CodeProblem.own);
      expect(await use('https://x.in/invite?ref=FRND22'), isNull);
      expect(r().usedCode, 'FRND22');
      expect(await use('ZZZ222'), CodeProblem.alreadyUsed);
    });

    test('codes can only be added in the first week', () async {
      // The sample player signed up two days ago.
      now = now.add(const Duration(days: 5));
      expect(await use('FRND22'), CodeProblem.tooLate);
    });

    test('the welcome bonus comes with the next goal, once', () async {
      await use('FRND22');
      final before = repo.progress.balance;
      final earnedBefore = repo.progress.earnedInPeriod(now);
      await claimAGoal();
      final bonus = repo.progress.transactions.first;
      expect(bonus.kind, TransactionKind.referralBonus);
      expect(bonus.amount, Referrals.welcomeBonus);
      expect(bonus.subtitle, WalletTransaction.referralWelcome);
      expect(r().welcomeBonusPaid, isTrue);

      final goalReward = repo.progress.transactions[1].amount;
      expect(
        repo.progress.balance,
        before + goalReward + Referrals.welcomeBonus,
      );
      // Bonuses don't use up the plan's earning limit.
      expect(repo.progress.earnedInPeriod(now), earnedBefore + goalReward);

      now = now.add(const Duration(days: 1));
      final count = repo.progress.transactions.length;
      await claimAGoal();
      expect(repo.progress.transactions.length, count + 1);
    });

    test('only friends rewarded this month count towards the cap', () {
      ReferralFriend friend(DateTime? at, int reward) => ReferralFriend(
        id: '$at-$reward',
        name: 'Priya',
        joinedAt: DateTime(2026, 11),
        qualifiedAt: at,
        reward: reward,
      );
      final referrals = Referrals(
        friends: [
          friend(null, 0),
          friend(DateTime(2026, 12, 5), 10),
          friend(DateTime(2026, 12, 6), 0),
          friend(DateTime(2026, 11, 30), 10),
        ],
      );
      expect(referrals.rewardedIn(DateTime(2026, 12, 18)), 1);
      expect(referrals.earned, 20);
    });
  });

  testWidgets('refer page: paste a link, then a friend pays out', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 18, 10);
    Get.testMode = true;
    addTearDown(Get.reset);
    final repo = FakeTaskRepository(clock: () => now);
    Get.put<TaskRepository>(repo);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': 'Join me! https://x.in/invite?ref=frnd22'}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en', 'US'),
        initialRoute: Routes.refer,
        getPages: [
          GetPage(
            name: Routes.refer,
            page: () => const ReferView(),
            binding: ReferBinding(),
          ),
        ],
      ),
    );
    await settle();
    expect(find.text('Invite friends, earn ₹10 each'), findsOneWidget);
    expect(find.text(repo.progress.referrals.myCode), findsOneWidget);
    expect(
      find.text('No friends yet. Share your link to get started.'),
      findsOneWidget,
    );

    // A pasted invite link becomes its code.
    await tester.tap(find.text('Paste'));
    await settle();
    expect(find.text('FRND22'), findsOneWidget);
    await tester.tap(find.text('Apply'));
    await settle();
    expect(find.text('You joined with code FRND22'), findsOneWidget);
    expect(
      find.text('Claim any goal to get your ₹5 welcome bonus.'),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 5));
    await settle();
    // The server sends the friend, first waiting and then rewarded.
    repo.setFriends([ReferralFriend(id: 'f1', name: 'Priya', joinedAt: now)]);
    await settle();
    expect(find.text('Waiting for their first goal'), findsOneWidget);
    repo.setFriends([
      ReferralFriend(
        id: 'f1',
        name: 'Priya',
        joinedAt: now,
        qualifiedAt: now,
        reward: Referrals.inviterReward,
      ),
    ]);
    await settle();
    expect(find.text('Waiting for their first goal'), findsNothing);
    expect(find.text('₹10 earned'), findsOneWidget);
    expect(find.text('1/10'), findsOneWidget);

    // Let the snackbars finish before the test ends.
    await tester.pump(const Duration(seconds: 5));
    await settle();
  });
}
