import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/screens/pin_lock_screen.dart';
import 'package:daftar_al_ustadh/screens/settings_screen.dart';
import 'package:daftar_al_ustadh/services/app_state.dart';
import 'package:daftar_al_ustadh/services/biometric_service.dart';
import 'package:daftar_al_ustadh/services/security_service.dart';
import 'package:daftar_al_ustadh/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  final repo = AppRepository.instance;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_bio_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/bio.db');
    final salt = SecurityService.generateSalt();
    final hash = SecurityService.hashPin('2580', salt);
    await repo.setSetting('pin_salt', salt);
    await repo.setSetting('pin_hash', hash);
    await repo.setSetting('biometric_enabled', '1');
    await repo.setSetting('privacy_accepted_version', '1.0');
    await AppStateController.instance.loadFromDatabase();
    await AppStateController.instance.resetPinLockout();
  });

  tearDown(() async {
    BiometricService.availableOverride = null;
    BiometricService.authenticateOverride = null;
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets(
    'failed biometric scan keeps app locked and falls back to PIN unlock',
    (tester) async {
      var authCalls = 0;
      BiometricService.authenticateOverride = () async {
        authCalls++;
        return false;
      };

      var unlocked = false;
      AppStateController.instance.lockIfProtected();
      expect(AppStateController.instance.isLocked, isTrue);
      expect(AppStateController.instance.biometricEnabled, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: PinLockScreen(onUnlocked: () => unlocked = true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Biometric was attempted and failed -> app MUST remain locked.
      expect(authCalls, greaterThanOrEqualTo(1));
      expect(unlocked, isFalse);
      expect(AppStateController.instance.isLocked, isTrue);

      // PIN input fallback is available and enabled.
      final pinField = find.byType(TextField);
      expect(pinField, findsOneWidget);
      expect(tester.widget<TextField>(pinField).enabled, isTrue);

      await tester.enterText(pinField, '2580');
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      // Verify PBKDF2 runs inside Isolate.run; wait until unlock finishes.
      await tester.runAsync(() async {
        for (var i = 0; i < 60 && !unlocked; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });

      expect(unlocked, isTrue);
      expect(AppStateController.instance.isLocked, isFalse);
    },
  );

  testWidgets(
    'turning off biometric switch in settings disables and persists it',
    (tester) async {
      BiometricService.availableOverride = () async => true;
      BiometricService.authenticateOverride = () async => true;

      expect(AppStateController.instance.biometricEnabled, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: SettingsScreen(),
          ),
        ),
      );
      final bioSwitchFinder = find.widgetWithText(
        SwitchListTile,
        'الفتح بالبصمة / الوجه',
      );
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
          if (find.byType(ListView).evaluate().isNotEmpty) break;
        }
      });
      await tester.pump(const Duration(milliseconds: 200));

      await tester.scrollUntilVisible(
        bioSwitchFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(bioSwitchFinder, findsOneWidget);
      expect(tester.widget<SwitchListTile>(bioSwitchFinder).value, isTrue);

      // Disable the biometric toggle via its Switch widget.
      final switchToggle = find.descendant(
        of: bioSwitchFinder,
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(switchToggle);
      await tester.pump();
      await tester.tap(switchToggle);
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (!AppStateController.instance.biometricEnabled) break;
        }
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(AppStateController.instance.biometricEnabled, isFalse);
      expect(tester.widget<SwitchListTile>(bioSwitchFinder).value, isFalse);

      // Verify persistence in SQLite and after reloading AppStateController.
      String persisted = '';
      await tester.runAsync(() async {
        persisted = await repo.getSetting('biometric_enabled');
        await AppStateController.instance.loadFromDatabase();
      });
      expect(persisted, '0');
      expect(AppStateController.instance.biometricEnabled, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  test('disabling PIN automatically disables biometrics', () async {
    expect(AppStateController.instance.biometricEnabled, isTrue);
    AppStateController.instance.setPinEnabled(false);
    expect(AppStateController.instance.biometricEnabled, isFalse);
    expect(await repo.getSetting('biometric_enabled'), '0');
  });
}
