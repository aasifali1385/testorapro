import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/data/repositories/task_repository.dart';
import 'package:testora/app/data/services/payment_api.dart';
import 'package:testora/app/modules/payment/bindings/payment_binding.dart';
import 'package:testora/app/modules/payment/views/payment_view.dart';
import 'package:testora/app/modules/plans/bindings/plans_binding.dart';
import 'package:testora/app/modules/plans/views/plans_view.dart';
import 'package:testora/app/routes/app_pages.dart';

/// Stands in for the payment server.
class FakePaymentApi implements PaymentApi {
  final List<Map<String, Object>> orders = [];
  PaymentFailureKind? failWith;
  OrderState state = OrderState.pending;

  @override
  Future<PaymentOrder> createOrder({
    required String planId,
    required int amountPaise,
  }) async {
    final fail = failWith;
    if (fail != null) throw PaymentFailure(fail);
    orders.add({'planId': planId, 'amountPaise': amountPaise});
    return PaymentOrder(
      orderId: 'ORD${orders.length}',
      upi:
          'upi://pay?pa=shop@bank&pn=Test%20Shop&am=${amountPaise / 100}&tr=ORD${orders.length}',
      expiresAt: DateTime.now().add(const Duration(minutes: 3)),
    );
  }

  @override
  Future<OrderState> orderState(String orderId) async => state;

  /// What the saved order says, as Firestore would report it.
  final StreamController<OrderState> saved = StreamController.broadcast();

  @override
  Stream<OrderState> watchOrder(String orderId) => saved.stream;

  final List<String> cancelled = [];

  @override
  Future<OrderState> cancelOrder(String orderId) async {
    cancelled.add(orderId);
    return state == OrderState.paid ? OrderState.paid : OrderState.expired;
  }
}

/// A little longer than the app waits between its checks.
const untilNextCheck = Duration(seconds: 12);

void main() {
  late DateTime now;
  late DemoTaskRepository repo;
  late FakePaymentApi api;

  setUp(() {
    now = DateTime(2026, 12, 12, 10);
    Get.testMode = true;
    repo = DemoTaskRepository(delay: Duration.zero, clock: () => now);
    Get.put<TaskRepository>(repo);
    api = FakePaymentApi();
    Get.put<PaymentApi>(api);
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

  /// The server answers [state] at the app's next check.
  Future<void> answer(WidgetTester tester, OrderState state) async {
    api.state = state;
    await tester.pump(untilNextCheck);
    await settle(tester);
    api.state = OrderState.pending;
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
    expect(find.text('Checkout'), findsNothing);
    await tester.tap(find.text('Continue to pay ₹24.50'));
    await settle(tester);
    // The payment page shows only the QR code the server sent.
    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('Most you can earn from tasks'), findsNothing);
    expect(find.text('Starter tester plan, 1 month'), findsOneWidget);
    expect(find.text('₹24.50'), findsOneWidget);
    expect(find.text('ORD1'), findsOneWidget);
    expect(find.text('Test Shop'), findsOneWidget);
    expect(find.textContaining('QR code expires in 2:5'), findsOneWidget);
    expect(find.text('Pay with a UPI app'), findsOneWidget);
    expect(find.text('Waiting for your payment'), findsOneWidget);
    expect(api.orders.single, {'planId': 'starter', 'amountPaise': 2450});
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.semanticsLabel, 'Scan and pay');

    // Nothing is bought until the server has the money.
    await answer(tester, OrderState.pending);
    expect(repo.progress.membership, isNull);
    expect(find.byType(QrImageView), findsOneWidget);

    // An expired QR code is replaced by a new order.
    await answer(tester, OrderState.expired);
    expect(find.byType(QrImageView), findsNothing);
    expect(
      find.text('This QR code has expired. Get a new one to pay.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(api.orders, hasLength(2));

    await answer(tester, OrderState.paid);
    expect(find.text('Checkout'), findsNothing);
    expect(find.text('Starter tester'), findsOneWidget);
    expect(find.text('Active until 12 Jan 2027'), findsOneWidget);
    expect(find.text('Your plan'), findsOneWidget);
    expect(repo.progress.membership!.paidPaise, 2450);
    expect(repo.progress.membership!.paymentRef, 'ORD2');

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
    expect(find.byType(QrImageView), findsOneWidget);
    expect(api.orders.last['amountPaise'], 9900);
    await answer(tester, OrderState.paid);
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
    // A guest has no sign-in to show the payment server.
    api.failWith = PaymentFailureKind.notSignedIn;
    await tester.tap(find.text('₹49 भुगतान के लिए आगे बढ़ें'));
    await settle(tester);
    expect(find.byType(QrImageView), findsNothing);
    expect(
      find.text('भुगतान का QR कोड पाने के लिए Google से साइन इन करें।'),
      findsOneWidget,
    );

    api.failWith = null;
    await tester.tap(find.text('फिर से कोशिश करें'));
    await settle(tester);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(api.orders.single['amountPaise'], 4900);
    expect(repo.progress.membership, isNull);
  });

  testWidgets('leaving asks: wait, or cancel the transaction', (tester) async {
    await open(tester, const Locale('en', 'US'));
    await tester.tap(find.text('Choose Starter'));
    await settle(tester);
    await tester.tap(find.text('Continue to pay ₹24.50'));
    await settle(tester);

    // Wait keeps the QR code.
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Leave this payment?'), findsOneWidget);
    expect(find.text('Time left'), findsOneWidget);
    await tester.tap(find.text('Keep waiting'));
    await settle(tester);
    expect(find.text('Checkout'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(api.cancelled, isEmpty);

    // Cancel tells the server and goes back to the plans.
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Cancel transaction'), findsOneWidget);
    await tester.tap(find.text('Cancel transaction'));
    await settle(tester);
    expect(api.cancelled, ['ORD1']);
    expect(find.text('Checkout'), findsNothing);
    expect(find.text('Transaction cancelled.'), findsOneWidget);
    expect(repo.progress.membership, isNull);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);

    // Coming back to the app checks at once, without waiting for the timer.
    await tester.tap(find.text('Choose Starter'));
    await settle(tester);
    await tester.tap(find.text('Continue to pay ₹24.50'));
    await settle(tester);
    api.state = OrderState.paid;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Payment received'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.text('Checkout'), findsNothing);
    expect(repo.progress.membership!.paymentRef, 'ORD2');
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('the saved order turning paid starts the plan at once', (
    tester,
  ) async {
    await open(tester, const Locale('en', 'US'));
    await tester.tap(find.text('Choose Starter'));
    await settle(tester);
    await tester.tap(find.text('Continue to pay ₹24.50'));
    await settle(tester);

    // No change while it is still pending.
    api.saved.add(OrderState.pending);
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);

    // Someone else's check found the payment: no wait for our own check.
    api.saved.add(OrderState.paid);
    await tester.pump();
    await tester.pump();
    expect(find.text('Payment received'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.text('Checkout'), findsNothing);
    expect(repo.progress.membership!.paymentRef, 'ORD1');
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });
}
