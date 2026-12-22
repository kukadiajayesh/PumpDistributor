import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How the phone checks who is holding it, named as its own settings name it.
enum UnlockMethod {
  faceId('Face ID', 'Face ID'),
  touchId('Touch ID', 'Touch ID'),
  fingerprint('Fingerprint', 'your fingerprint'),

  /// An iPhone with neither set up, which asks for its passcode instead.
  passcode('Passcode', 'your passcode');

  const UnlockMethod(this.label, this.phrase);

  /// Starts a sentence or a title: "Fingerprint unlock".
  final String label;

  /// Sits inside a sentence: "asks for your fingerprint".
  final String phrase;
}

/// Fingerprint (or face) unlock for an already signed-in session.
///
/// The backend session stays as it is; this only decides whether the app
/// asks the device's biometric check before showing it. The setting is per
/// user and per device.
class BiometricService {
  BiometricService({LocalAuthentication? auth})
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  static String _key(String userId) => 'bio_unlock_$userId';

  /// Whether this device can check a fingerprint or face at all. False on
  /// the web and wherever the plugin is missing (tests).
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      // Supported means a fingerprint/face is enrolled *or* the phone has a
      // PIN/pattern/password, so every user with a screen lock can use it.
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// What to call the check on this device. Only iOS says which kind it has;
  /// Android reports how strong the sensor is, not what it reads.
  Future<UnlockMethod> method() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return UnlockMethod.fingerprint;
    }
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) return UnlockMethod.faceId;
      if (types.contains(BiometricType.fingerprint)) {
        return UnlockMethod.touchId;
      }
    } catch (_) {
      // Fall through: the passcode is what the prompt will ask for.
    }
    return UnlockMethod.passcode;
  }

  Future<bool> isEnabledFor(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key(userId)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabledFor(String userId, bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (enabled) {
        await prefs.setBool(_key(userId), true);
      } else {
        await prefs.remove(_key(userId));
      }
    } catch (_) {
      // Not persisted; the toggle still applies for this run.
    }
  }

  /// Shows the system prompt. True only when the user passed it.
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // Fingerprint/face first; the device PIN is the fallback for phones
        // with nothing enrolled or a sensor that will not read.
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
