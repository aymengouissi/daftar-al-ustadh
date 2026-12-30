import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/main.dart';
import 'package:daftar_al_ustadh/screens/pin_lock_screen.dart';
import 'package:daftar_al_ustadh/screens/privacy_policy_screen.dart';
import 'package:daftar_al_ustadh/services/app_state.dart';
import 'package:daftar_al_ustadh/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_light_theme_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/theme.db');
    await AppRepository.instance.setSetting('privacy_accepted_version', '');
    await AppRepository.instance.setSetting('pin_hash', '');
    await AppRepository.instance.setSetting('pin_salt', '');
    await AppRepository.instance.setSetting('biometric_enabled', '0');
    await AppStateController.instance.loadFromDatabase();
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets(
    'app stays in light theme when system dark mode is enabled',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(const DaftarAlUstadhApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify platform really reports dark mode during the test.
      expect(
        MediaQuery.platformBrightnessOf(
          tester.element(find.byType(PrivacyPolicyScreen)),
        ),
        Brightness.dark,
      );

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.darkTheme, isNull);
      expect(materialApp.theme?.brightness, Brightness.light);

      final privacyTheme =
          Theme.of(tester.element(find.byType(PrivacyPolicyScreen)));
      expect(privacyTheme.brightness, Brightness.light);
      expect(privacyTheme.colorScheme.brightness, Brightness.light);
      expect(privacyTheme.scaffoldBackgroundColor, AppColors.background);
      expect(privacyTheme.colorScheme.surface, AppColors.surface);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'PIN lock screen stays in light theme when system dark mode is enabled',
    (tester) async {
      await tester.runAsync(() async {
        await AppRepository.instance.setSetting('pin_salt', 'salt');
        await AppRepository.instance.setSetting('pin_hash', 'hash');
        await AppStateController.instance.loadFromDatabase();
      });
      AppStateController.instance.lockIfProtected();

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(const DaftarAlUstadhApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final theme = Theme.of(tester.element(find.byType(PinLockScreen)));
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppColors.background);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
