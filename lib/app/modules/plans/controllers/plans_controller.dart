import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/date_format.dart';
import '../../../data/models/plan.dart';

class PlansController extends GetxController with WatchesProgress {
  final RxBool joining = false.obs;

  List<Plan> get plans => repository.plans;

  bool isCurrent(Plan plan) => membership?.planId == plan.id;
  bool canJoin(Plan plan) => progress.value.canJoin(plan, now);

  /// Joins [plan]. Returns true when it is running.
  Future<bool> join(Plan plan) async {
    if (joining.value) return false;
    joining.value = true;
    try {
      await repository.joinPlan(plan);
      syncProgress();
      AppSnackbar.success(
        'plan.joined_body'.trParams({
          'date': formatDate(progress.value.membership!.lastDay),
        }),
        title: 'plan.joined_title'.trParams({'name': plan.name}),
      );
      return true;
    } catch (e, st) {
      debugPrint('Joining a plan failed: $e\n$st');
      AppSnackbar.error('common.try_again'.tr);
      return false;
    } finally {
      joining.value = false;
    }
  }
}
