import 'package:get/get.dart';

import '../../../data/repositories/task_repository.dart';
import '../../../data/services/payment_api.dart';
import '../controllers/payment_controller.dart';

class PaymentBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PaymentController>(() {
      final id = Get.parameters['id'];
      final plan = Get.find<TaskRepository>().planById(id);
      // PlanCanBeBoughtMiddleware redirects other ids before this runs.
      if (plan == null) throw StateError('Unknown plan "$id"');
      return PaymentController(plan, Get.find<PaymentApi>());
    });
  }
}
