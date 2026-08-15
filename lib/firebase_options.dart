import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCf5lSYa2LhKBlfagiwPI2Ga49hx64X86Q',
    appId: '1:468523415080:web:bb98953529ca75ff3a671d',
    messagingSenderId: '468523415080',
    projectId: 'vedarya-9a319',
    authDomain: 'vedarya-9a319.firebaseapp.com',
    storageBucket: 'vedarya-9a319.firebasestorage.app',
    measurementId: 'G-M8G3KTR81F',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBJwmvjoGFg8t6EfobmmJYDIkuEzuEVeFs',
    appId: '1:468523415080:android:5fb3f9c1c46085a63a671d',
    messagingSenderId: '468523415080',
    projectId: 'vedarya-9a319',
    storageBucket: 'vedarya-9a319.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyC6sgwHikS5KgzIaXDOfq3t67cBTt-cFy0',
    appId: '1:468523415080:ios:46f2098e552e2f613a671d',
    messagingSenderId: '468523415080',
    projectId: 'vedarya-9a319',
    storageBucket: 'vedarya-9a319.firebasestorage.app',
    iosBundleId: 'com.pumpwarranty.pumpWarrantyApp',
  );
  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyC6sgwHikS5KgzIaXDOfq3t67cBTt-cFy0',
    appId: '1:468523415080:ios:46f2098e552e2f613a671d',
    messagingSenderId: '468523415080',
    projectId: 'vedarya-9a319',
    storageBucket: 'vedarya-9a319.firebasestorage.app',
    iosBundleId: 'com.pumpwarranty.pumpWarrantyApp',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCf5lSYa2LhKBlfagiwPI2Ga49hx64X86Q',
    appId: '1:468523415080:web:c1cd44529a85f2923a671d',
    messagingSenderId: '468523415080',
    projectId: 'vedarya-9a319',
    authDomain: 'vedarya-9a319.firebaseapp.com',
    storageBucket: 'vedarya-9a319.firebasestorage.app',
    measurementId: 'G-MCJV2C1PG5',
  );
}
