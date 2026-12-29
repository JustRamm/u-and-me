import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'user_preferences_store.dart';

/// Enforces device biometric / screen-lock authentication on app launch
/// (when already logged in) and after extended background inactivity.
class BiometricLockService {
  BiometricLockService._();
  static final BiometricLockService instance = BiometricLockService._();

  static const Duration inactivityTimeout = Duration(minutes: 2);

  final LocalAuthentication _auth = LocalAuthentication();

  final ValueNotifier<bool> isLocked = ValueNotifier<bool>(false);
  final ValueNotifier<String?> lockMessage = ValueNotifier<String?>(null);

  bool _isAuthenticating = false;

  /// Locks and prompts for biometric/device unlock when a logged-in user launches the app.
  Future<void> checkAndLockOnStartup() async {
    if (!UserPreferencesStore.isLoggedIn()) return;
    isLocked.value = true;
    await authenticate();
  }

  /// Locks and prompts for biometric/device unlock after extended background inactivity.
  Future<void> onAppResumed(Duration backgroundDuration) async {
    if (!UserPreferencesStore.isLoggedIn()) return;
    if (backgroundDuration < inactivityTimeout) return;
    isLocked.value = true;
    await authenticate();
  }

  /// Prompts the user's phone biometric or screen lock (PIN/Pattern/Password).
  /// Requires the user to have a phone lock configured before entering the app.
  Future<bool> authenticate() async {
    if (_isAuthenticating) return false;
    _isAuthenticating = true;
    lockMessage.value = null;

    try {
      final bool isSupported = await _auth.isDeviceSupported();
      final bool canCheckBiometrics = await _auth.canCheckBiometrics;
      final List<BiometricType> availableBiometrics =
          canCheckBiometrics ? await _auth.getAvailableBiometrics() : const [];

      if (!isSupported || (!canCheckBiometrics && availableBiometrics.isEmpty)) {
        lockMessage.value =
            'Please set up a phone biometric or screen lock (Fingerprint, Face, or PIN) in your device Settings to enter U & ME.';
        isLocked.value = true;
        return false;
      }

      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: 'Verify your identity to unlock U & ME',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );

      if (didAuthenticate) {
        isLocked.value = false;
        lockMessage.value = null;
        return true;
      } else {
        lockMessage.value = 'Authentication cancelled. Unlock to continue.';
        isLocked.value = true;
        return false;
      }
    } on PlatformException catch (e) {
      debugPrint('[BiometricLockService] Auth error: ${e.code} - ${e.message}');
      if (e.code == 'NotAvailable' ||
          e.code == 'NotEnrolled' ||
          e.code == 'PasscodeNotSet') {
        lockMessage.value =
            'No phone biometric or screen lock is set up. Enable Fingerprint, Face, or PIN in Settings to enter.';
      } else {
        lockMessage.value = 'Unlock required to access U & ME.';
      }
      isLocked.value = true;
      return false;
    } catch (e) {
      debugPrint('[BiometricLockService] Unexpected auth error: $e');
      lockMessage.value = 'Unlock required to access U & ME.';
      isLocked.value = true;
      return false;
    } finally {
      _isAuthenticating = false;
    }
  }

  void unlockAfterSignOut() {
    isLocked.value = false;
    lockMessage.value = null;
  }
}
