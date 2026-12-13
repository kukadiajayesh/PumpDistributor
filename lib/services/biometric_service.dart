import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      if (!await _auth.isDeviceSupported()) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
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
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
