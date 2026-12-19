import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app/config/app_config.dart';
import 'app/core/theme/app_theme.dart';
import 'app/core/translations/app_translations.dart';
import 'app/core/utils/invite_link.dart';
import 'app/data/repositories/task_repository.dart';
import 'app/data/services/auth_service.dart';
import 'app/data/services/firestore_data.dart';
import 'app/data/services/payment_api.dart';
import 'app/data/services/plan_sync.dart';
import 'app/data/services/settings_service.dart';
import 'app/data/services/wallet_sync.dart';
import 'app/routes/app_pages.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await _initServices();
  } catch (e, st) {
    // Without this, a startup failure leaves a blank white screen.
    debugPrint('Startup failed: $e\n$st');
    runApp(StartupErrorApp(error: e));
    return;
  }

  runApp(const TestoraApp());
}

/// App-wide services that live for the whole app lifetime.
Future<void> _initServices() async {
  final settings = await Get.putAsync(SettingsService.init, permanent: true);

  // Opened from an invite link: keep the code until the player signs in.
  final invite = InviteLink.fromLaunch();
  if (invite != null) settings.pendingInviteCode = invite;

  if (!AppConfig.isDemo) {
    // TODO: register the server-backed TaskRepository here.
    throw UnimplementedError(
      'Only the demo build exists. Run without '
      '--dart-define=DEMO=false.',
    );
  }
  Get.put<TaskRepository>(
    DemoTaskRepository(
      savedJson: settings.demoProgress,
      onSave: settings.saveDemoProgress,
    ),
    permanent: true,
  );
  final auth = await Get.putAsync(() => AuthService().init(), permanent: true);
  Get.put<PaymentApi>(
    MojpayApi(
      url: AppConfig.paymentApiUrl,
      idToken: auth.idToken,
      orderDocument: FirestoreData.order,
    ),
    permanent: true,
  );

  // The plans on sale and the signed-in user's bought plan come from the
  // server's database.
  final plans = PlanSync(
    repository: Get.find<TaskRepository>(),
    loadPlans: FirestoreData.plans,
    membershipOf: FirestoreData.membership,
  );
  await plans.loadCatalog();
  plans.followUser(auth.currentUser?.uid);

  // Every wallet entry of the signed-in user is saved to the database.
  final wallet = WalletSync(
    repository: Get.find<TaskRepository>(),
    save: FirestoreData.saveTransactions,
    savedIds: settings.savedTransactionIds,
    onSaved: settings.addSavedTransactionIds,
  );
  wallet.followUser(auth.currentUser?.uid);

  ever(auth.firebaseUser, (user) {
    plans.followUser(user?.uid);
    wallet.followUser(user?.uid);
  });
}

class TestoraApp extends StatelessWidget {
  const TestoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Testora Pro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      translations: AppTranslations(),
      locale: Get.find<SettingsService>().locale,
      fallbackLocale: SettingsService.supportedLocales.first,
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
      defaultTransition: Transition.fadeIn,
    );
  }
}

/// Shown instead of a blank screen when Firebase or services fail to start.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.error_outline_rounded, size: 56),
                const SizedBox(height: 16),
                const Text(
                  "Testora Pro couldn't start",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  kDebugMode
                      ? '$error'
                      : 'Please check your connection and try again.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
