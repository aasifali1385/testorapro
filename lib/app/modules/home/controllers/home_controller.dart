import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/invite_code_field.dart';
import '../../../core/widgets/celebration.dart';
import '../../../data/models/game_offer.dart';
import '../../../data/models/player_progress.dart';
import '../../../data/models/referral.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/settings_service.dart';
import '../../../routes/app_pages.dart';

class HomeController extends GetxController with WatchesProgress {
  final AuthService _auth = Get.find<AuthService>();

  /// Selected genre filter; null shows every game.
  final RxnString genre = RxnString();

  final RxBool checkingIn = false.obs;

  String get inviterReward => formatRupees(Referrals.inviterRewardPaise);
  String get welcomeBonus => formatRupees(Referrals.welcomeBonusPaise);

  @override
  void onReady() {
    super.onReady();
    _usePendingInviteCode();
  }

  /// Signs the player up with the invite code from a link or the sign-in
  /// screen, once.
  Future<void> _usePendingInviteCode() async {
    final settings = Get.find<SettingsService>();
    final code = settings.pendingInviteCode;
    if (code == null) return;
    settings.pendingInviteCode = null;
    // A link opened again later, by someone who already joined, says nothing.
    if (!_p.referrals.canEnterCode(_now)) return;
    try {
      await repository.useReferralCode(code);
      AppSnackbar.success(
        'refer.code_applied'.trParams({'bonus': welcomeBonus}),
        title: 'refer.code_applied_title'.tr,
      );
    } on ReferralException catch (e) {
      AppSnackbar.error(codeProblemText(e.problem));
    } catch (e, st) {
      debugPrint('Invite code failed: $e\n$st');
    }
  }

  /// Set to show the reward popup.
  final Rxn<Reward> reward = Rxn<Reward>();

  PlayerProgress get _p => progress.value;
  DateTime get _now => now;

  String get name => _auth.displayName;
  String? get photoUrl => _auth.currentUser?.photoURL;

  int get balancePaise => _p.balancePaise;
  int get earnedTodayPaise => _p.earnedOn(_now);
  int get goalsDoneToday => _p.goalsDoneOn(_now);

  // ---- Daily check-in ----

  int get streak => _p.streakOn(_now);
  bool get canCheckIn => _p.canCheckIn(_now);

  /// The cycle day (1 to 7) highlighted today.
  int get checkInDay =>
      canCheckIn ? _p.nextCheckInDay(_now) : _p.todayCheckInDay(_now);

  int get nextCheckInReward => _p.nextCheckInReward(_now);

  Future<void> checkIn() async {
    if (checkingIn.value || !canCheckIn) return;
    checkingIn.value = true;
    try {
      final tx = await repository.checkIn();
      if (tx == null) return;
      syncProgress();
      reward.value = Reward(
        title: 'reward.checkin'.trParams({
          'day': '${_p.todayCheckInDay(_now)}',
        }),
        amountPaise: tx.amountPaise,
        caption: 'checkin.done'.tr,
        note: 'reward.added'.trParams({
          'balance': formatRupees(_p.balancePaise),
        }),
      );
    } catch (e, st) {
      debugPrint('Check-in failed: $e\n$st');
      AppSnackbar.error('common.try_again'.tr);
    } finally {
      checkingIn.value = false;
    }
  }

  // ---- Games ----

  List<GameOffer> get _all => repository.games;

  List<String> get genres => _all.map((g) => g.genre).toSet().toList()..sort();

  Iterable<GameOffer> get _filtered {
    final selected = genre.value;
    return selected == null ? _all : _all.where((g) => g.genre == selected);
  }

  List<GameOffer> get featured => _all.where((g) => g.featured).toList();

  /// Installed games that still have goals to finish or claim.
  List<GameOffer> get playing =>
      _filtered.where((g) => _p.isInstalled(g) && !_p.isFinished(g)).toList();

  List<GameOffer> get newGames =>
      _filtered.where((g) => !_p.isInstalled(g)).toList();

  List<GameOffer> get finished => _filtered.where(_p.isFinished).toList();

  int goalsDone(GameOffer game) => _p.goalsClaimed(game);
  int earnedFrom(GameOffer game) => _p.earnedFrom(game);

  /// What the whole game pays on the player's plan.
  int totalFor(GameOffer game) => _p.totalFor(game, _now);
  int readyToClaim(GameOffer game) => _p.readyToClaim(game, _now);

  /// Today's goal in [game], or null if it's done for today (or finished).
  GameGoal? todayGoal(GameOffer game) =>
      _p.doneToday(game, _now) ? null : _p.currentGoal(game);

  void selectGenre(String? value) =>
      genre.value = genre.value == value ? null : value;

  void openGame(GameOffer game, {required String heroTag}) =>
      Get.toNamed(Routes.gameDetails(game.id), arguments: {'heroTag': heroTag});

  void openRefer() => Get.toNamed(Routes.refer);

  void openPlans() => Get.toNamed(Routes.plans);

  void openWallet() => Get.toNamed(Routes.wallet);

  void openProfile() => Get.toNamed(Routes.profile);
}
