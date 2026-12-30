import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import '../utils/platform_info.dart';

/// الفتح بالبصمة / الوجه / Windows Hello، فوق رمز PIN ولا يحل محله.
class BiometricService {
  BiometricService._();

  static final LocalAuthentication _auth = LocalAuthentication();

  /// بدائل للاختبارات فقط.
  static Future<bool> Function()? availableOverride;
  static Future<bool> Function()? authenticateOverride;

  static Future<bool> isAvailable() async {
    if (availableOverride != null) return availableOverride!();
    try {
      if (!await _auth.isDeviceSupported()) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate({required String reason}) async {
    if (authenticateOverride != null) return authenticateOverride!();
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'فتح دفتر الأستاذ',
            cancelButton: 'استعمال الرمز',
          ),
          IOSAuthMessages(cancelButton: 'استعمال الرمز'),
        ],
        options: AuthenticationOptions(
          // local_auth_windows throws UnsupportedError when biometricOnly is true.
          biometricOnly: !AppPlatform.isWindows,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
