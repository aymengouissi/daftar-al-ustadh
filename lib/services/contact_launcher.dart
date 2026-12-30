import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/formatters.dart';
import 'app_state.dart';

/// بادئة الأرقام الوهمية في الوضع التجريبي: 0550 00 00 XX
const String demoPhonePrefix = '05500000';

bool isBlockedDemoUri(Uri uri, {required bool demoMode}) {
  if (!demoMode) return false;
  final raw = uri.host == 'wa.me' ? uri.pathSegments.first : uri.path;
  final phone = AppFormatters.normalizeAlgerianPhone(raw);
  return phone != null && phone.startsWith(demoPhonePrefix);
}

String _extractPhoneFromUri(Uri uri) {
  if (uri.host == 'wa.me' && uri.pathSegments.isNotEmpty) {
    return uri.pathSegments.first;
  }
  return uri.path;
}

Future<bool> launchContact(
  BuildContext context,
  Uri uri, {
  LaunchMode mode = LaunchMode.platformDefault,
}) async {
  if (isBlockedDemoUri(uri, demoMode: AppStateController.instance.demoMode)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('هذا رقم تجريبي، لن يُرسل إليه شيء')),
    );
    return false;
  }
  bool launched = false;
  try {
    launched = await launchUrl(uri, mode: mode);
  } catch (_) {
    launched = false;
  }
  if (!launched && context.mounted) {
    final phone = _extractPhoneFromUri(uri);
    final label = switch (uri.scheme) {
      'tel' => 'لا يوجد تطبيق اتصال مثبّت على الجهاز',
      'sms' => 'لا يوجد تطبيق رسائل SMS مثبّت على الجهاز',
      _ => 'تعذّر فتح الرابط تلقائياً',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(phone.isNotEmpty ? '$label ($phone)' : label),
        action: phone.isNotEmpty
            ? SnackBarAction(
                label: 'نسخ الرقم',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: phone));
                },
              )
            : null,
      ),
    );
  }
  return launched;
}
