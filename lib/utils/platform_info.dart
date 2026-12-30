import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

/// Helper for platform-aware behavior across Android, iOS, and desktop targets.
class AppPlatform {
  AppPlatform._();

  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isLinux => !kIsWeb && Platform.isLinux;
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isDesktop => isWindows || isLinux || isMacOS;
  static bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
}
