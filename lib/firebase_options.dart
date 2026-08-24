import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart' show appFlavor;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Reads [appFlavor] (the `--flavor` name, baked in at compile time) rather
/// than `AppFlavorConfig.current` to pick the Android/iOS variant: this
/// getter also runs inside firebase_messaging's background-message isolate,
/// which never executes `main()`/`bootstrap()`, so any runtime-set static
/// would be uninitialized there.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return switch (appFlavor) {
          'distributor' => androidDistributor,
          'dealer' => androidDealer,
          _ => android,
        };
      case TargetPlatform.iOS:
        return switch (appFlavor) {
          'distributor' => iosDistributor,
          'dealer' => iosDealer,
          _ => ios,
        };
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
    apiKey: 'AIzaSyBzyrfSmUYSeB_nFUqNGDnJrFiNiUgtuIk',
    appId: '1:138069688092:web:712575102674fbe86d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    authDomain: 'vedarya-221a8.firebaseapp.com',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    measurementId: 'G-25G5CVY0JY',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDXr5jhV8gh7CbTOz-VSK_uRchpO1yQ-xg',
    appId: '1:138069688092:android:72a374ca29efd81a6d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCsXxFhj7VumoTpNy273LUQ3LX5__bcJQw',
    appId: '1:138069688092:ios:9d19fc821ba86f276d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    iosBundleId: 'com.vedarya.app',
  );

  /// `com.vedarya.app.distributor`
  static const FirebaseOptions androidDistributor = FirebaseOptions(
    apiKey: 'AIzaSyDXr5jhV8gh7CbTOz-VSK_uRchpO1yQ-xg',
    appId: '1:138069688092:android:469b1f90f93455c16d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
  );

  /// `com.vedarya.app.distributor`
  static const FirebaseOptions iosDistributor = FirebaseOptions(
    apiKey: 'AIzaSyCsXxFhj7VumoTpNy273LUQ3LX5__bcJQw',
    appId: '1:138069688092:ios:0ce920d1843c03ba6d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    iosBundleId: 'com.vedarya.app.distributor',
  );

  /// `com.vedarya.app.dealer`
  static const FirebaseOptions androidDealer = FirebaseOptions(
    apiKey: 'AIzaSyDXr5jhV8gh7CbTOz-VSK_uRchpO1yQ-xg',
    appId: '1:138069688092:android:886ca73536b460956d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
  );

  /// `com.vedarya.app.dealer`
  static const FirebaseOptions iosDealer = FirebaseOptions(
    apiKey: 'AIzaSyCsXxFhj7VumoTpNy273LUQ3LX5__bcJQw',
    appId: '1:138069688092:ios:c6ce4a11e65082906d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    iosBundleId: 'com.vedarya.app.dealer',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCsXxFhj7VumoTpNy273LUQ3LX5__bcJQw',
    appId: '1:138069688092:ios:9d19fc821ba86f276d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    iosBundleId: 'com.vedarya.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyBzyrfSmUYSeB_nFUqNGDnJrFiNiUgtuIk',
    appId: '1:138069688092:web:8af4e58989fc3ff66d44d9',
    messagingSenderId: '138069688092',
    projectId: 'vedarya-221a8',
    authDomain: 'vedarya-221a8.firebaseapp.com',
    storageBucket: 'vedarya-221a8.firebasestorage.app',
    measurementId: 'G-K7BRN80G6Y',
  );
}
