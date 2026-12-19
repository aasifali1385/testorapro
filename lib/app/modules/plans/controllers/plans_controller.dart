import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../data/models/plan.dart';
import '../../../routes/app_pages.dart';

class PlansController extends GetxController with WatchesProgress {
  List<Plan> get plans => repository.plans;

  bool isCurrent(Plan plan) => membership?.planId == plan.id;
  bool canJoin(Plan plan) => progress.value.canJoin(plan, now);

  void openPayment(Plan plan) => Get.toNamed(Routes.payFor(plan.id));
}
