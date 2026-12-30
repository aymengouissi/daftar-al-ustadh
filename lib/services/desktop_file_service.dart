import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/platform_info.dart';

/// Saves a generated file via native Save As dialog on desktop (Windows/macOS/Linux),
/// or opens the system share sheet on mobile (Android/iOS).
class DesktopFileService {
  DesktopFileService._();

  static Future<bool> saveOrShareFile(
    BuildContext context, {
    required File file,
    required String dialogTitle,
    required String shareText,
    required List<String> allowedExtensions,
    Rect? sharePositionOrigin,
  }) async {
    if (!AppPlatform.isDesktop) {
      await Share.shareXFiles(
        [XFile(file.path)],
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return true;
    }

    String? initialDir;
    try {
      initialDir = (await getApplicationDocumentsDirectory()).path;
    } catch (_) {
      initialDir = null;
    }

    final suggestedName = p.basename(file.path);
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: dialogTitle,
      fileName: suggestedName,
      initialDirectory: initialDir,
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      lockParentWindow: true,
    );

    if (savePath == null || savePath.trim().isEmpty) {
      return false;
    }

    var finalPath = savePath.trim();
    if (allowedExtensions.isNotEmpty) {
      final hasMatchingExt = allowedExtensions.any(
        (ext) => finalPath.toLowerCase().endsWith('.${ext.toLowerCase()}'),
      );
      if (!hasMatchingExt) {
        finalPath = '$finalPath.${allowedExtensions.first}';
      }
    }

    final destFile = File(finalPath);
    if (!await destFile.parent.exists()) {
      await destFile.parent.create(recursive: true);
    }
    if (p.normalize(file.path) != p.normalize(destFile.path)) {
      await file.copy(destFile.path);
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text('تم حفظ الملف بنجاح: ${p.basename(destFile.path)}'),
          action: SnackBarAction(
            label: 'فتح',
            onPressed: () {
              launchUrl(Uri.file(destFile.path));
            },
          ),
        ),
      );
    }
    return true;
  }

  /// Opens the app's local documents folder in the system file explorer.
  static Future<void> openDocumentsFolder(BuildContext context) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final launched = await launchUrl(Uri.file(dir.path));
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('مسار الملفات: ${dir.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر فتح المجلد: $e')),
        );
      }
    }
  }
}
