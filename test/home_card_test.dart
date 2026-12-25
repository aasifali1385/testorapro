import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/core/utils/money.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/auth_service.dart';
import 'package:testora/app/data/services/settings_service.dart';
import 'package:testora/app/modules/home/bindings/home_binding.dart';
import 'package:testora/app/modules/home/views/home_view.dart';

import 'support/fake_task_repository.dart';

class _Auth extends GetxService implements AuthService {
  @override
  String get displayName => 'Player';
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Settings extends GetxService implements SettingsService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  tearDown(Get.reset);

  testWidgets('a game card shows what the goals pay, not how many there are', (
    tester,
  ) async {
    // Wider than a phone: the letters of the test font are extra wide.
    tester.view.physicalSize = const Size(1800, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Get.testMode = true;
    final now = DateTime(2026, 12, 1, 12);
    final repository = FakeTaskRepository(clock: () => now);
    Get.put<TaskRepository>(repository);
    Get.put<AuthService>(_Auth());
    Get.put<SettingsService>(_Settings());

    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en', 'US'),
        initialBinding: HomeBinding(),
        home: const HomeView(),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    final game = repository.games.firstWhere((g) => g.id == 'word-garden');
    final pays = repository.progress.totalFor(game, now);
    expect(pays, isNot(game.rewardGoalCount));
    expect(
      find.text(
        '${game.rewardGoalCount} goals · earn up to ${formatRupees(pays)}',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
