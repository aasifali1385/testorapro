import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:testora/app/config/app_config.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/modules/payment/bindings/payment_binding.dart';
import 'package:testora/app/modules/payment/views/payment_view.dart';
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
          GetPage(
            name: Routes.payment,
            page: () => const PaymentView(),
            binding: PaymentBinding(),
          ),
        ],
      ),
    );
    await settle(tester);
  }

  Future<void> pay(WidgetTester tester, String utr, String button) async {
    await tester.enterText(find.byType(TextFormField), utr);
    await tester.ensureVisible(find.text(button));
    await settle(tester);
    await tester.tap(find.text(button));
    await settle(tester);
  }

  testWidgets('buy Starter at half price by UPI, then move up to Silver', (
    tester,
  ) async {
    await open(tester, const Locale('en', 'US'));
    expect(find.text('Become a paid tester'), findsOneWidget);
    expect(
      find.text('50% off the Starter plan until 31 Dec 2026'),
      findsOneWidget,
    );
    expect(find.text('50% OFF'), findsOneWidget);
    expect(find.text('₹24.50'), findsOneWidget);
    expect(find.text('Earn up to ₹98 a month'), findsOneWidget);

    // The payment page shows the QR code and everything needed to pay.
    // Plan details come first, in a sheet.
    await tester.tap(find.text('Choose Starter'));
    await settle(tester);
    expect(find.text('Starter tester'), findsOneWidget);
    expect(find.text('50% off ₹49'), findsOneWidget);
    expect(find.text('12 Jan 2027'), findsOneWidget);
    expect(find.text('Most you can earn from tasks'), findsOneWidget);
    expect(find.text('Pay for Starter'), findsNothing);
    await tester.tap(find.text('Continue to pay ₹24.50'));
    await settle(tester);
    // The payment page is only about paying.
    expect(find.text('Pay for Starter'), findsOneWidget);
    expect(find.text('Most you can earn from tasks'), findsNothing);
    expect(find.text('50% off ₹49'), findsNothing);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('₹24.50'), findsWidgets);
    expect(find.text(AppConfig.upiId), findsOneWidget);
    final code = repo.progress.referrals.myCode;
    expect(find.text('Testora Starter $code'), findsOneWidget);
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.semanticsLabel, 'Scan and pay');

    // A wrong transaction ID is refused; nothing is bought.
    await pay(tester, '1234', 'I have paid');
    expect(
      find.text('Enter the 12-digit transaction ID from your UPI app.'),
      findsOneWidget,
    );
    expect(repo.progress.membership, isNull);

    await pay(tester, '123456789012', 'I have paid');
    expect(find.text('Pay for Starter'), findsNothing);
    expect(find.text('Starter tester'), findsOneWidget);
    expect(find.text('Active until 12 Jan 2027'), findsOneWidget);
    expect(find.text('Your plan'), findsOneWidget);
    expect(repo.progress.membership!.paidPaise, 2450);
    expect(repo.progress.membership!.paymentRef, '123456789012');

    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tester.tap(find.text('Choose Silver'));
    await settle(tester);
    expect(
      find.textContaining('This replaces your Starter plan'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue to pay ₹99'));
    await settle(tester);
    expect(find.text('Pay ₹99 in a UPI app'), findsOneWidget);
    await pay(tester, '999988887777', 'I have paid');
    expect(find.text('Silver tester'), findsOneWidget);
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
    expect(find.text('50% छूट'), findsNothing);
    await tester.tap(find.text('Starter चुनें'));
    await settle(tester);
    await tester.tap(find.text('₹49 भुगतान के लिए आगे बढ़ें'));
    await settle(tester);
    expect(find.text('UPI ऐप से ₹49 भुगतान करें'), findsOneWidget);
    expect(find.text('मैंने भुगतान कर दिया'), findsOneWidget);
    expect(repo.progress.membership, isNull);
  });
}
