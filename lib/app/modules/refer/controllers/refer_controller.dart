import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/invite_link.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/invite_code_field.dart';
import '../../../data/models/referral.dart';
import '../../../data/repositories/task_repository.dart';

/// Refer and earn: share your code, follow invited friends, and add the code
/// you were invited with.
class ReferController extends GetxController with WatchesProgress {
  /// Set to show the reward popup.
  final Rxn<Reward> reward = Rxn<Reward>();

  /// Friend with a demo action in flight.
  final RxnString busyFriendId = RxnString();
  final RxBool addingFriend = false.obs;

  Referrals get referrals => progress.value.referrals;
  String get code => referrals.myCode;
  String get link => InviteLink.web(code);

  int get rewardedThisMonth => referrals.rewardedIn(now);
  bool get canEnterCode => referrals.canEnterCode(now);

  String get inviterReward => formatRupees(Referrals.inviterRewardPaise);
  String get welcomeBonus => formatRupees(Referrals.welcomeBonusPaise);

  /// DEMO tools are only offered by the demo repository.
  DemoTaskRepository? get _demo => repository is DemoTaskRepository
      ? repository as DemoTaskRepository
      : null;
  bool get hasDemoTools => _demo != null;

  String get _message => 'refer.message'.trParams({
    'code': code,
    'bonus': welcomeBonus,
    'link': link,
  });

  Future<void> copyCode() async {
    await Clipboard.setData(ClipboardData(text: code));
    AppSnackbar.success('refer.code_copied'.tr);
  }

  Future<void> copyLink() async {
    await Clipboard.setData(ClipboardData(text: _message));
    AppSnackbar.success('refer.link_copied'.tr);
  }

  /// WhatsApp opens with the message ready, on the web and in the app.
  Future<void> shareOnWhatsApp() async {
    final url = Uri.https('wa.me', '/', {'text': _message});
    try {
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened) await copyLink();
    } catch (e) {
      debugPrint('Could not open WhatsApp: $e');
      await copyLink();
    }
  }

  /// Returns an error to show, or null when the code was applied.
  Future<String?> applyCode(String text) async {
    try {
      await repository.useReferralCode(text);
      syncProgress();
      AppSnackbar.success(
        'refer.code_applied'.trParams({'bonus': welcomeBonus}),
        title: 'refer.code_applied_title'.tr,
      );
      return null;
    } on ReferralException catch (e) {
      return codeProblemText(e.problem);
    } catch (e, st) {
      debugPrint('Applying an invite code failed: $e\n$st');
      return 'common.try_again'.tr;
    }
  }

  Future<void> demoAddFriend() async {
    final demo = _demo;
    if (demo == null || addingFriend.value) return;
    addingFriend.value = true;
    try {
      await demo.demoFriendJoins();
    } finally {
      addingFriend.value = false;
    }
  }

  Future<void> demoFriendFinishesGoal(ReferralFriend friend) async {
    final demo = _demo;
    if (demo == null || busyFriendId.value != null) return;
    busyFriendId.value = friend.id;
    try {
      final tx = await demo.demoFriendFinishesGoal(friend.id);
      syncProgress();
      if (tx == null) {
        AppSnackbar.info(
          'refer.capped_body'.trParams({
            'cap': '${Referrals.monthlyRewardCap}',
          }),
          title: 'refer.status_capped'.tr,
        );
        return;
      }
      reward.value = Reward(
        title: 'refer.friend_reward_title'.tr,
        amountPaise: tx.amountPaise,
        caption: 'refer.friend_reward_caption'.trParams({'name': friend.name}),
        note: 'reward.added'.trParams({
          'balance': formatRupees(progress.value.balancePaise),
        }),
      );
    } finally {
      busyFriendId.value = null;
    }
  }
}
