import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../config/app_config.dart';
import '../../routes/app_pages.dart';
import 'settings_service.dart';

/// Thrown with a user-friendly [message] when sign-in fails.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Single source of truth for authentication. Registered once in `main()`.
class AuthService extends GetxService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final SettingsService _settings = Get.find<SettingsService>();

  /// The signed-in Firebase user, or null when signed out.
  final Rxn<User> firebaseUser = Rxn<User>();

  /// DEMO: lets people try the app without a Google account. The real app
  /// has no guests, even on a device that was one in the demo.
  late final RxBool isGuest = (AppConfig.isDemo && _settings.isGuest).obs;

  User? get currentUser => firebaseUser.value;
  bool get isLoggedIn => firebaseUser.value != null || isGuest.value;

  /// The account ID: the Firebase user ID, or the fixed demo ID for guests.
  String? get uid =>
      currentUser?.uid ?? (isGuest.value ? AppConfig.demoUid : null);

  /// Proves to the payment server who is signed in. Null for guests.
  Future<String?> idToken() async => currentUser?.getIdToken();

  String get displayName {
    final name = currentUser?.displayName;
    if (name != null && name.isNotEmpty) return name;
    return isGuest.value ? 'common.guest'.tr : 'common.player'.tr;
  }

  bool _googleReady = false;

  Future<AuthService> init() async {
    firebaseUser.value = _auth.currentUser;
    firebaseUser.bindStream(_auth.authStateChanges());
    ever<User?>(firebaseUser, _onAuthChanged);

    if (!kIsWeb) await _initGoogle();
    return this;
  }

  /// Never throws: a Google config problem must not stop the app launching.
  Future<void> _initGoogle() async {
    try {
      // On Android the web client ID is read from google-services.json.
      await _googleSignIn.initialize();
      _googleReady = true;
    } catch (e) {
      debugPrint('Google Sign-In initialize failed: $e');
    }
  }

  /// Sends the user to login whenever the session ends, whether they signed
  /// out or Firebase ended it (account disabled or deleted, token revoked).
  void _onAuthChanged(User? user) {
    if (user != null || isGuest.value) return;
    final route = Get.currentRoute;
    if (route == Routes.login || route == Routes.splash) return;
    Get.offAllNamed(Routes.login);
  }

  /// Returns the signed-in user, or null if the user closed the account picker.
  Future<User?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final result = await _auth.signInWithPopup(GoogleAuthProvider());
        return result.user;
      }

      if (!_googleReady) await _initGoogle();
      if (!_googleReady) {
        throw AuthFailure('auth.unavailable'.tr);
      }

      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw AuthFailure('auth.no_token'.tr);
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result = await _auth.signInWithCredential(credential);
      return result.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw AuthFailure(e.description ?? 'auth.google_failed'.tr);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_firebaseMessage(e));
    }
  }

  void continueAsGuest() {
    isGuest.value = true;
    _settings.isGuest = true;
  }

  Future<void> signOut() async {
    if (isGuest.value) {
      isGuest.value = false;
      _settings.isGuest = false;
      Get.offAllNamed(Routes.login);
      return;
    }
    if (!kIsWeb && _googleReady) {
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        // Still sign out of Firebase, which is what the app relies on.
        debugPrint('Google sign-out failed: $e');
      }
    }
    await _auth.signOut();
  }

  String _firebaseMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
        return 'auth.offline'.tr;
      case 'user-disabled':
        return 'auth.disabled'.tr;
      case 'account-exists-with-different-credential':
        return 'auth.exists'.tr;
      case 'too-many-requests':
        return 'auth.too_many'.tr;
      default:
        return e.message ?? 'auth.failed'.tr;
    }
  }
}
