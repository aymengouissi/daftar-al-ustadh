import 'dart:io';

import 'package:daftar_al_ustadh/data/app_repository.dart';
import 'package:daftar_al_ustadh/data/database_helper.dart';
import 'package:daftar_al_ustadh/main.dart';
import 'package:daftar_al_ustadh/services/app_state.dart';
import 'package:daftar_al_ustadh/widgets/desktop_sidebar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('daftar_desktop_layout_');
    await DatabaseHelper.instance.openForTesting('${tempDir.path}/desktop.db');
    await AppRepository.instance.setSetting('privacy_accepted_version', '1.0');
    await AppRepository.instance.setSetting('pin_hash', '');
    await AppRepository.instance.setSetting('pin_salt', '');
    await AppRepository.instance.setSetting('biometric_enabled', '0');
    await AppStateController.instance.loadFromDatabase();
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> pumpAtSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(const DaftarAlUstadhApp());
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> disposeAndFlush(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
  }

  testWidgets('renders extended RTL sidebar on wide desktop window (1280x800)',
      (tester) async {
    await pumpAtSize(tester, const Size(1280, 800));

    final sidebarFinder = find.byType(DesktopSidebar);
    expect(sidebarFinder, findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    final sidebar = tester.widget<DesktopSidebar>(sidebarFinder);
    expect(sidebar.extended, isTrue);
    expect(find.text('أدوات سريعة'), findsOneWidget);
    expect(find.text('Ctrl+1'), findsOneWidget);

    // Navigate to Groups via sidebar
    await tester.runAsync(() async {
      await tester.tap(find.text('الأفواج'));
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.widget<DesktopSidebar>(sidebarFinder).selectedIndex, 1);

    await disposeAndFlush(tester);
  });

  testWidgets('renders compact rail on medium desktop window (960x720)',
      (tester) async {
    await pumpAtSize(tester, const Size(960, 720));

    final sidebarFinder = find.byType(DesktopSidebar);
    expect(sidebarFinder, findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.widget<DesktopSidebar>(sidebarFinder).extended, isFalse);

    await disposeAndFlush(tester);
  });

  testWidgets('renders bottom NavigationBar on narrow mobile window (700x900)',
      (tester) async {
    await pumpAtSize(tester, const Size(700, 900));

    expect(find.byType(DesktopSidebar), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);

    await disposeAndFlush(tester);
  });
}
