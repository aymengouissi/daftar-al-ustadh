import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../services/security_service.dart';

enum RecoveryResult { success, wrong, lockedOut, notConfigured }

/// Holds app-wide reactive preferences backed locally by SQLite `app_settings`.
class AppStateController extends ChangeNotifier {
  AppStateController._();
  static final AppStateController instance = AppStateController._();

  bool _biometricEnabled = false;
  bool _demoMode = false;
  bool _privacyAccepted = false;
  int _dataVersion = 0;
  bool _hasPin = false;
  bool _isLocked = false;
  int _lockTimeoutSeconds = 30;
  int _overdueGraceDay = 5;
  int _failedPinAttempts = 0;
  DateTime? _lockoutUntil;
  bool _initialized = false;

  Locale get locale => const Locale('ar');
  String get currency => 'DZD';
  bool get biometricEnabled => _biometricEnabled && _hasPin;
  bool get demoMode => _demoMode;
  bool get privacyAccepted => _privacyAccepted;
  int get dataVersion => _dataVersion;
  bool get hasPin => _hasPin;
  bool get isLocked => _isLocked;
  int get lockTimeoutSeconds => _lockTimeoutSeconds;
  int get overdueGraceDay => _overdueGraceDay;
  int get failedPinAttempts => _failedPinAttempts;
  DateTime? get lockoutUntil => _lockoutUntil;
  bool get initialized => _initialized;

  Duration remainingLockoutDuration([DateTime? now]) {
    final until = _lockoutUntil;
    if (until == null) return Duration.zero;
    final ref = now ?? DateTime.now();
    final diff = until.difference(ref);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isPinLockedOut([DateTime? now]) {
    return remainingLockoutDuration(now) > Duration.zero;
  }

  Future<void> loadFromDatabase() async {
    final repo = AppRepository.instance;
    final pinHash = await repo.getSetting('pin_hash', fallback: '');
    final timeoutRaw =
        await repo.getSetting('pin_lock_timeout_seconds', fallback: '30');
    final graceRaw = await repo.getSetting('overdue_grace_day', fallback: '5');
    final attemptsRaw =
        await repo.getSetting('pin_failed_attempts', fallback: '0');
    final lockoutRaw =
        await repo.getSetting('pin_lockout_until', fallback: '');

    _hasPin = pinHash.isNotEmpty;
    // القفل عند الإقلاع فقط، لا عند إعادة التحميل.
    if (!_initialized) _isLocked = _hasPin;
    _biometricEnabled = await repo.getSetting('biometric_enabled') == '1';
    _demoMode = await repo.getSetting('demo_mode_active') == '1';
    _privacyAccepted =
        await repo.getSetting('privacy_accepted_version') == '1.0';
    _lockTimeoutSeconds = (int.tryParse(timeoutRaw) ?? 30).clamp(5, 3600);
    _overdueGraceDay = (int.tryParse(graceRaw) ?? 5).clamp(1, 28);
    _failedPinAttempts = int.tryParse(attemptsRaw) ?? 0;
    _lockoutUntil = lockoutRaw.isEmpty ? null : DateTime.tryParse(lockoutRaw);
    _initialized = true;

    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _biometricEnabled = enabled && _hasPin;
    await AppRepository.instance
        .setSetting('biometric_enabled', _biometricEnabled ? '1' : '0');
    notifyListeners();
  }

  Future<void> refreshDemoMode() async {
    _demoMode =
        await AppRepository.instance.getSetting('demo_mode_active') == '1';
    notifyListeners();
  }

  Future<void> acceptPrivacy() async {
    await AppRepository.instance
        .setSetting('privacy_accepted_version', '1.0');
    _privacyAccepted = true;
    notifyListeners();
  }

  void notifyDataChanged() {
    _dataVersion++;
    notifyListeners();
  }

  Future<void> setLockTimeoutSeconds(int seconds) async {
    final clamped = seconds.clamp(5, 3600);
    _lockTimeoutSeconds = clamped;
    await AppRepository.instance
        .setSetting('pin_lock_timeout_seconds', '$clamped');
    notifyListeners();
  }

  Future<void> setOverdueGraceDay(int day) async {
    final clamped = day.clamp(1, 28);
    _overdueGraceDay = clamped;
    await AppRepository.instance.setSetting('overdue_grace_day', '$clamped');
    notifyListeners();
  }

  /// Increments failed PIN attempts and persists escalating lockout timestamp.
  Future<Duration> recordFailedPinAttempt([DateTime? now]) async {
    final ref = now ?? DateTime.now();
    _failedPinAttempts++;
    final duration =
        SecurityService.lockoutDurationForAttempts(_failedPinAttempts);
    if (duration > Duration.zero) {
      _lockoutUntil = ref.add(duration);
    }
    await AppRepository.instance
        .setSetting('pin_failed_attempts', '$_failedPinAttempts');
    await AppRepository.instance.setSetting(
      'pin_lockout_until',
      _lockoutUntil?.toIso8601String() ?? '',
    );
    notifyListeners();
    return duration;
  }

  /// يتحقق من رمز الاسترجاع بنفس عدّاد المنع المتصاعد الخاص بالـ PIN.
  Future<RecoveryResult> attemptRecoveryCode(String input) async {
    if (isPinLockedOut()) return RecoveryResult.lockedOut;
    final repo = AppRepository.instance;
    final salt = await repo.getSetting('pin_recovery_salt');
    final hash = await repo.getSetting('pin_recovery_hash');
    if (salt.isEmpty || hash.isEmpty) return RecoveryResult.notConfigured;
    final ok =
        await SecurityService.verifyRecoveryCodeAsync(input, salt, hash);
    if (ok) {
      await resetPinLockout();
      return RecoveryResult.success;
    }
    await recordFailedPinAttempt();
    return isPinLockedOut() ? RecoveryResult.lockedOut : RecoveryResult.wrong;
  }

  Future<void> resetPinLockout() async {
    _failedPinAttempts = 0;
    _lockoutUntil = null;
    await AppRepository.instance.setSetting('pin_failed_attempts', '0');
    await AppRepository.instance.setSetting('pin_lockout_until', '');
    notifyListeners();
  }

  void setPinEnabled(bool enabled) {
    _hasPin = enabled;
    if (!enabled) {
      _isLocked = false;
      _failedPinAttempts = 0;
      _lockoutUntil = null;
      setBiometricEnabled(false);
    }
    notifyListeners();
  }

  void unlock() {
    _isLocked = false;
    notifyListeners();
  }

  void lockIfProtected() {
    if (_hasPin) {
      _isLocked = true;
      notifyListeners();
    }
  }
}
