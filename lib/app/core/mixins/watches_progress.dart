import 'dart:async';

import 'package:get/get.dart';

import '../../data/models/plan.dart';
import '../../data/models/player_progress.dart';
import '../../data/repositories/task_repository.dart';

/// Gives a controller a reactive copy of the player's progress that follows
/// [TaskRepository.changes] while the controller is alive.
mixin WatchesProgress on GetxController {
  final TaskRepository repository = Get.find<TaskRepository>();

  late final Rx<PlayerProgress> progress = repository.progress.obs;

  /// The current time from the repository, so daily rules can be tested.
  DateTime get now => repository.now();

  /// The running plan and its terms, or null without one.
  Membership? get membership => progress.value.activePlan(now);
  Plan? get activePlan => repository.planById(membership?.planId);

  /// Task rewards so far in this plan month, and the most they can reach.
  int get periodEarnedPaise => progress.value.earnedInPeriod(now);
  int get periodLimitPaise => progress.value.limitFor(now);

  /// The plan whose launch offer is running, if any.
  Plan? get offerPlan =>
      repository.plans.firstWhereOrNull((p) => p.hasOfferOn(now));

  StreamSubscription<PlayerProgress>? _progressSub;

  @override
  void onInit() {
    super.onInit();
    _progressSub = repository.changes.listen((p) => progress.value = p);
  }

  /// Stream events arrive asynchronously, so call this right after awaiting a
  /// repository action when the next line reads the new progress.
  void syncProgress() => progress.value = repository.progress;

  @override
  void onClose() {
    _progressSub?.cancel();
    super.onClose();
  }
}
