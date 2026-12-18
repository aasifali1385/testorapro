import 'package:get/get.dart';

import '../../../data/repositories/task_repository.dart';
import '../controllers/game_controller.dart';

class GameBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<GameController>(() {
      final id = Get.parameters['id'] ?? '';
      final game = Get.find<TaskRepository>().gameById(id);
      // GameExistsMiddleware redirects unknown ids before this runs.
      if (game == null) throw StateError('Unknown game "$id"');
      return GameController(game);
    });
  }
}
