import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Firebase is not set up for this platform.');
  }

  // From the web app's firebaseConfig block.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: "AIzaSyCXkSWDcRISUZAxEM_AnUj1eVlyNnhtN_4",
    authDomain: "testorapro.firebaseapp.com",
    projectId: "testorapro",
    storageBucket: "testorapro.firebasestorage.app",
    messagingSenderId: "357918439041",
    appId: "1:357918439041:web:31af76ebce4544088a7f80",
  );

  // From android/app/google-services.json.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDdLjThYUlYqr6N_R1UG3x8PBMsFidfMAo',
    appId: '1:357918439041:android:d149cb7559ca23908a7f80',
    messagingSenderId: '357918439041',
    projectId: 'testorapro',
    storageBucket: 'testorapro.firebasestorage.app',
  );
}
