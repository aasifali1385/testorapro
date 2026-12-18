import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/modules/plans/bindings/plans_binding.dart';
import 'package:testora/app/modules/plans/views/plans_view.dart';
import 'package:testora/app/routes/app_pages.dart';

void main() {
  late DateTime now;
  late DemoTaskRepository repo;

  setUp(() {
    now = DateTime(2026, 12, 12, 10);
    Get.testMode = true;
    repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    Get.put<TaskRepository>(repo);
  });

  tearDown(Get.reset);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: locale,
        initialRoute: Routes.plans,
        getPages: [
          GetPage(
            name: Routes.plans,
            page: () => const PlansView(),
            binding: PlansBinding(),
          ),
        ],
      ),
    );
    await settle(tester);
  }

  testWidgets('join Starter for free, then move up to Silver', (tester) async {
    await open(tester, const Locale('en', 'US'));
    expect(find.text('Become a paid tester'), findsOneWidget);
    expect(find.text('Earn up to ₹98 a month'), findsOneWidget);
    expect(find.text('Earn up to ₹998 a month'), findsOneWidget);

    await tester.tap(find.text('Start free'));
    await settle(tester);
    expect(find.text('Join Starter'), findsOneWidget);
    expect(find.text('31 Dec 2026'), findsOneWidget);
    await tester.tap(find.text('Start free').last);
    await settle(tester);
    expect(find.text('Join Starter'), findsNothing);
    expect(find.text('Starter tester'), findsOneWidget);
    expect(find.text('Active until 31 Dec 2026'), findsOneWidget);
    expect(find.text('Your plan'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tester.tap(find.text('Choose Silver'));
    await settle(tester);
    expect(
      find.textContaining('This replaces your Starter plan'),
      findsOneWidget,
    );
    await tester.tap(find.text('Pay ₹99 with UPI'));
    await settle(tester);
    expect(find.text('Silver tester'), findsOneWidget);
    expect(find.text('Active until 12 Jan 2027'), findsOneWidget);
    expect(find.text('Available when your current plan ends'), findsOneWidget);
    // Let the snackbar close before the test ends.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('from 1 January Starter costs ₹49 (Hindi fits too)', (
    tester,
  ) async {
    now = DateTime(2027);
    await open(tester, const Locale('hi', 'IN'));
    expect(find.text('मुफ़्त शुरू करें'), findsNothing);
    await tester.tap(find.text('Starter चुनें'));
    await settle(tester);
    expect(find.text('UPI से ₹49 भुगतान करें'), findsOneWidget);
    expect(repo.progress.membership, isNull);
  });
}
