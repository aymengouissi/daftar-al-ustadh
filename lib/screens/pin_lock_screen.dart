import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/biometric_service.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';

class PinLockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const PinLockScreen({super.key, required this.onUnlocked});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final TextEditingController _pinController = TextEditingController();
  String _error = '';
  bool _checking = false;
  Timer? _lockoutTimer;
  Duration _remainingLockout = Duration.zero;

  @override
  void initState() {
    super.initState();
    _syncLockoutState();
    if (AppStateController.instance.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  Future<void> _tryBiometric() async {
    if (!mounted) return;
    final ok = await BiometricService.authenticate(
      reason: 'افتح دفتر الأستاذ بالبصمة أو الوجه',
    );
    if (!ok || !mounted) return;
    await AppStateController.instance.resetPinLockout();
    AppStateController.instance.unlock();
    widget.onUnlocked();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  void _syncLockoutState() {
    _lockoutTimer?.cancel();
    final rem = AppStateController.instance.remainingLockoutDuration();
    setState(() => _remainingLockout = rem);
    if (rem > Duration.zero) {
      _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        final next = AppStateController.instance.remainingLockoutDuration();
        if (next <= Duration.zero) {
          timer.cancel();
          setState(() {
            _remainingLockout = Duration.zero;
            _error = '';
          });
        } else {
          setState(() => _remainingLockout = next);
        }
      });
    }
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds;
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    if (mins > 0) {
      return '$mins:${secs.toString().padLeft(2, '0')}';
    }
    return '$secs ثانية';
  }

  Future<void> _verify() async {
    if (_checking || _remainingLockout > Duration.zero) return;
    final pin = _pinController.text.trim();
    if (pin.isEmpty) return;
    setState(() {
      _checking = true;
      _error = '';
    });

    final salt = await AppRepository.instance.getSetting('pin_salt');
    final hash = await AppRepository.instance.getSetting('pin_hash');
    final result = await SecurityService.verifyPinDetailedAsync(pin, salt, hash);

    if (!mounted) return;
    if (result.isValid) {
      // Automatically migrate legacy hash to PBKDF2-HMAC-SHA256.
      if (result.needsMigration) {
        final newSalt = SecurityService.generateSalt();
        final newHash = await SecurityService.hashPinAsync(pin, newSalt);
        await AppRepository.instance.setSetting('pin_salt', newSalt);
        await AppRepository.instance.setSetting('pin_hash', newHash);
      }
      await AppStateController.instance.resetPinLockout();
      AppStateController.instance.unlock();
      widget.onUnlocked();
    } else {
      final lockout = await AppStateController.instance.recordFailedPinAttempt();
      if (!mounted) return;
      final attempts = AppStateController.instance.failedPinAttempts;
      setState(() {
        _checking = false;
        _pinController.clear();
        if (lockout > Duration.zero) {
          _error = 'محاولات خاطئة كثيرة. تم القفل لمدة ${_formatDuration(lockout)}.';
        } else {
          final left = SecurityService.maxFreeAttempts - attempts;
          _error = left > 0
              ? '${S.wrongPin} (تبقى $left محاولات قبل القفل المؤقت)'
              : S.wrongPin;
        }
      });
      if (lockout > Duration.zero) {
        _syncLockoutState();
      }
    }
  }

  Future<void> _showForgotPinFlow() async {
    final codeCtrl = TextEditingController();
    String dialogError = '';
    bool busy = false;

    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('استرجاع رمز PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'أدخل رمز الاسترجاع الذي حفظته عند تفعيل القفل لإنشاء رمز PIN جديد دون فقدان بياناتك.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'XXXX-XXXX-XXXX',
                  errorText: dialogError.isEmpty ? null : dialogError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(S.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                if (busy) return;
                busy = true;
                final result = await AppStateController.instance
                    .attemptRecoveryCode(codeCtrl.text.trim());
                busy = false;
                if (!ctx.mounted) return;
                if (result == RecoveryResult.success) {
                  Navigator.pop(ctx, true);
                  return;
                }
                setDialogState(() {
                  dialogError = switch (result) {
                    RecoveryResult.notConfigured =>
                      'لا يوجد رمز استرجاع محفوظ على هذا الجهاز.',
                    RecoveryResult.lockedOut =>
                      'الإدخال موقوف مؤقتاً (${_formatDuration(AppStateController.instance.remainingLockoutDuration())})',
                    _ => 'رمز الاسترجاع غير صحيح.',
                  };
                });
              },
              child: const Text('تحقق'),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    if (mounted) _syncLockoutState();

    if (verified != true || !mounted) return;

    // Allow creating a new PIN + generate a new one-time recovery code.
    final newPinCtrl = TextEditingController();
    String pinErr = '';
    final createdPin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('إنشاء رمز PIN جديد'),
          content: TextField(
            controller: newPinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: '4 إلى 6 أرقام',
              counterText: '',
              errorText: pinErr.isEmpty ? null : pinErr,
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                final p = newPinCtrl.text.trim();
                if (!SecurityService.isValidPinFormat(p)) {
                  setDialogState(() {
                    pinErr = 'الرمز يجب أن يكون من 4 إلى 6 أرقام';
                  });
                  return;
                }
                Navigator.pop(ctx, p);
              },
              child: Text(S.save),
            ),
          ],
        ),
      ),
    );
    newPinCtrl.dispose();

    if (createdPin == null || !mounted) return;

    final newSalt = SecurityService.generateSalt();
    final newHash = await SecurityService.hashPinAsync(createdPin, newSalt);
    final newRecoveryCode = SecurityService.generateRecoveryCode();
    final newRecoverySalt = SecurityService.generateSalt();
    final newRecoveryHash =
        await SecurityService.hashRecoveryCodeAsync(
        newRecoveryCode, newRecoverySalt);

    await AppRepository.instance.setSetting('pin_salt', newSalt);
    await AppRepository.instance.setSetting('pin_hash', newHash);
    await AppRepository.instance
        .setSetting('pin_recovery_salt', newRecoverySalt);
    await AppRepository.instance
        .setSetting('pin_recovery_hash', newRecoveryHash);
    await AppStateController.instance.resetPinLockout();

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('رمز الاسترجاع الجديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'اكتب هذا الرمز واحفظه في مكان آمن. لن يظهر مرة أخرى، وتحتاجه إذا نسيت رمز PIN مستقبلاً.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            SelectableText(
              newRecoveryCode,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: newRecoveryCode));
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('تم نسخ رمز الاسترجاع')),
                );
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('نسخ الرمز'),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حفظت الرمز'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    AppStateController.instance.unlock();
    widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final isLockedOut = _remainingLockout > Duration.zero;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 84,
                      height: 84,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    S.appTitle,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isLockedOut
                        ? 'الإدخال موقوف مؤقتاً (${_formatDuration(_remainingLockout)})'
                        : S.enterPin,
                    style: TextStyle(
                      color: isLockedOut
                          ? AppColors.danger
                          : AppColors.textSecondary,
                      fontWeight:
                          isLockedOut ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _pinController,
                    enabled: !isLockedOut && !_checking,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '••••',
                      errorText: _error.isEmpty ? null : _error,
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                    onSubmitted: (_) => _verify(),
                  ),
                  const SizedBox(height: 16),
                  if (AppStateController.instance.biometricEnabled)
                    TextButton.icon(
                      onPressed: _tryBiometric,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('الفتح بالبصمة / الوجه'),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (_checking || isLockedOut) ? null : _verify,
                      icon: const Icon(Icons.lock_open_outlined),
                      label: Text(S.unlock),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _checking ? null : _showForgotPinFlow,
                    child: const Text('نسيت الرمز؟'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
