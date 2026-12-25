import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../data/models/game_offer.dart';
import '../../../data/models/player_progress.dart';
import '../../../data/models/referral.dart';
import '../../../routes/app_pages.dart';

/// One game and its goals: Install → Start a goal → Check progress → Claim.
/// "Install" opens the game if it is on the phone, else its store page.
class GameController extends GetxController with WatchesProgress {
  GameController(this.game);

  final GameOffer game;

  /// Matches the icon tapped on Home, so it flies into this page.
  late final String heroTag =
      (Get.arguments as Map?)?['heroTag'] as String? ?? 'game-${game.id}';

  /// Goal with a request in flight.
  final RxnString busyGoalId = RxnString();

  /// Set to show the reward popup.
  final Rxn<Reward> reward = Rxn<Reward>();

  PlayerProgress get _p => progress.value;

  bool get isInstalled => _p.isInstalled(game);
  GoalStatus statusOf(GameGoal goal) => _p.statusOf(game, goal, now);
  int progressOf(GameGoal goal) => _p.progressOf(game, goal);
  int get earned => _p.earnedFrom(game);
  int get totalReward => _p.totalFor(game, now);

  /// What a claimed goal paid, or what it is worth on the player's plan.
  int paidOrReward(GameGoal goal) {
    final p = _p.goal(game, goal);
    return p.claimed ? p.paid ?? goal.reward : _p.rewardFor(goal, now);
  }

  /// What claiming pays now: less than the reward when the plan's earning
  /// limit is almost used up.
  int payoutFor(GameGoal goal) => _p.payoutFor(goal, now);

  int get goalsDone => _p.goalsClaimed(game);
  int get goalsTotal => game.rewardGoalCount;
  bool get isFinished => _p.isFinished(game);

  /// Today's goal for this game is claimed; the next unlocks tomorrow.
  bool get doneToday => !isFinished && _p.doneToday(game, now);

  /// Re-reads the rules when the clock passes midnight on this screen.
  void dayChanged() => progress.refresh();

  void openPlans() => Get.toNamed(Routes.plans);

  Future<void> install() => start(game.installGoal);

  Future<void> start(GameGoal goal) => _run(goal, () async {
    final opened = await repository.start(game, goal);
    if (goal.kind != GoalKind.install) return;
    syncProgress();
    if (opened) {
      // The real app has just opened the game (on the website: its store
      // page). The demo's games are made up, so it says so instead.
      if (game.storeUrl == null) {
        AppSnackbar.success(
          'game.installed_body'.trParams({'name': game.name}),
          title: 'game.installed_title'.tr,
        );
      }
      return;
    }
    // Not on this phone (or removed again): to the store. Tapping the button again after
    // installing opens the game and unlocks the goals.
    final storeUrl = game.storeUrl;
    if (storeUrl == null ||
        !await launchUrl(
          Uri.parse(storeUrl),
          mode: LaunchMode.externalApplication,
        )) {
      AppSnackbar.error('common.try_again'.tr);
    }
  });

  Future<void> checkProgress(GameGoal goal) => _run(goal, () async {
    await repository.checkProgress(game, goal);
    syncProgress();
    if (statusOf(goal) == GoalStatus.completed) {
      AppSnackbar.success('game.goal_reached'.tr, title: goal.title);
    } else {
      AppSnackbar.info(
        'game.keep_playing'.trParams({
          'value': '${progressOf(goal)}',
          'target': '${goal.target}',
          'unit': goal.unit,
        }),
        title: goal.title,
      );
    }
  });

  Future<void> claim(GameGoal goal) => _run(goal, () async {
    final hadWelcomeBonus = _p.referrals.awaitingWelcomeBonus;
    final tx = await repository.claim(game, goal);
    if (tx == null) return;
    syncProgress();
    final gotWelcomeBonus =
        hadWelcomeBonus && !_p.referrals.awaitingWelcomeBonus;
    final balance = formatRupees(_p.balance);
    reward.value = Reward(
      title: 'reward.collected'.tr,
      amount: tx.amount,
      caption: '${goal.title} · ${game.name}',
      note: gotWelcomeBonus
          ? 'reward.welcome_too'.trParams({
              'bonus': formatRupees(Referrals.welcomeBonus),
              'balance': balance,
            })
          : 'reward.added'.trParams({'balance': balance}),
    );
  });

  Future<void> _run(GameGoal goal, Future<void> Function() action) async {
    if (busyGoalId.value != null) return;
    busyGoalId.value = goal.id;
    try {
      await action();
    } catch (e, st) {
      debugPrint('Goal action failed: $e\n$st');
      AppSnackbar.error('common.try_again'.tr);
    } finally {
      busyGoalId.value = null;
    }
  }
}
