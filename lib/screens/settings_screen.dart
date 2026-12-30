import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../services/app_state.dart';
import '../services/biometric_service.dart';
import '../services/desktop_file_service.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/platform_info.dart';
import 'privacy_policy_screen.dart';
import 'reports_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loading = true;
  bool _busy = false;
  bool _weeklyReminder = true;
  bool _biometricAvailable = false;
  bool _demoModeActive = false;
  String _teacherName = '';
  String _centerName = '';
  String _lastBackupAt = '';
  Map<String, int> _counts = {
    'groups': 0,
    'students': 0,
    'payments': 0,
    'expenses': 0,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final teacherName =
        await AppRepository.instance.getSetting('teacher_name');
    final centerName = await AppRepository.instance.getSetting('center_name');
    final lastBackup =
        await AppRepository.instance.getSetting('last_backup_at');
    final reminder = await AppRepository.instance.getSetting(
      'weekly_backup_reminder',
      fallback: '1',
    );
    final counts = await AppRepository.instance.getAppCounts();
    final demoActive = await AppRepository.instance.isDemoModeActive();
    final bioAvailable = await BiometricService.isAvailable();
    if (!mounted) return;
    setState(() {
      _teacherName = teacherName;
      _centerName = centerName;
      _lastBackupAt = lastBackup;
      _weeklyReminder = reminder != '0';
      _counts = counts;
      _demoModeActive = demoActive;
      _biometricAvailable = bioAvailable;
      _loading = false;
    });
  }

  String _formatLastBackup() {
    if (_lastBackupAt.isEmpty) {
      return 'لم يتم حفظ نسخة احتياطية بعد';
    }
    final d = DateTime.tryParse(_lastBackupAt);
    if (d == null) return _lastBackupAt;
    final names = AppFormatters.arabicMonths;
    return 'آخر نسخة محفوظة: ${d.day} ${names[d.month - 1]} ${d.year}';
  }

  Future<void> _exitDemoMode() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الخروج من الوضع التجريبي'),
        content: const Text(
          'سيتم حذف كل البيانات التجريبية والبدء من جديد بتطبيق فارغ',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الخروج'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppRepository.instance.exitDemoMode();
    await AppStateController.instance.refreshDemoMode();
    AppStateController.instance.notifyDataChanged();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _confirmDeleteAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف كل البيانات'),
        content: const Text(
          'سيتم حذف جميع التلاميذ والأفواج والحصص والحضور والمدفوعات والمصاريف والأسماء المسجّلة نهائياً.\n\n'
          'لا يمكن التراجع عن هذا الإجراء. يُنصح بحفظ نسخة احتياطية (JSON) أولاً.\n\n'
          'ملاحظة: سيبقى رمز القفل (PIN) وإعدادات البصمة كما هي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await AppRepository.instance.deleteAllData();
      await AppStateController.instance.refreshDemoMode();
      AppStateController.instance.notifyDataChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف جميع البيانات بنجاح')),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر حذف البيانات: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBiometric(bool enable) async {
    final state = AppStateController.instance;
    if (enable && !state.hasPin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أنشئ رمز PIN أولاً قبل تفعيل الفتح بالبصمة / الوجه'),
        ),
      );
      return;
    }
    if (enable) {
      final ok = await BiometricService.authenticate(
        reason: 'تأكيد البصمة أو الوجه لتفعيل الفتح السريع',
      );
      if (!ok) return;
    }
    await state.setBiometricEnabled(enable);
    if (mounted) setState(() {});
  }

  Rect _computeShareOrigin(BuildContext ctx) {
    final screenSize = MediaQuery.sizeOf(ctx);
    final fallback = Rect.fromLTWH(
      (screenSize.width / 2)
          .clamp(1.0, screenSize.width > 1 ? screenSize.width - 1 : 1.0),
      (screenSize.height / 2)
          .clamp(1.0, screenSize.height > 1 ? screenSize.height - 1 : 1.0),
      1,
      1,
    );

    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) {
      return fallback;
    }

    final origin = box.localToGlobal(Offset.zero);
    final rect = origin & box.size;
    final bounds = Offset.zero & screenSize;
    final clipped = rect.intersect(bounds);
    if (clipped.width > 0 && clipped.height > 0) {
      return clipped;
    }
    return fallback;
  }

  Future<void> _exportBackup(BuildContext originContext) async {
    final sharePositionOrigin = _computeShareOrigin(originContext);
    setState(() => _busy = true);
    try {
      final jsonStr = await AppRepository.instance.exportBackupJson();
      final dir = await getApplicationDocumentsDirectory();
      final today = AppFormatters.toIsoDate();
      final file = File('${dir.path}/daftar_backup_$today.json');
      await file.writeAsString(jsonStr);

      if (!mounted) return;
      await DesktopFileService.saveOrShareFile(
        context,
        file: file,
        dialogTitle: 'حفظ النسخة الاحتياطية',
        shareText: 'نسخة احتياطية لتطبيق دفتر الأستاذ ($today)',
        allowedExtensions: ['json'],
        sharePositionOrigin: sharePositionOrigin,
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر إنشاء النسخة الاحتياطية: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.single.path == null) {
        return;
      }

      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      final preview = AppRepository.instance.parseBackupPreview(content);

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('معاينة النسخة الاحتياطية'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('إصدار المخطط: v${preview.schemaVersion}'),
              Text('تاريخ التصدير: ${preview.exportedAt.split('T').first}'),
              const SizedBox(height: 8),
              Text('• الأفواج: ${preview.groupsCount}'),
              Text('• التلاميذ: ${preview.studentsCount}'),
              Text('• الحصص: ${preview.sessionsCount}'),
              Text('• المدفوعات: ${preview.paymentsCount}'),
              Text('• المصاريف: ${preview.expensesCount}'),
              const SizedBox(height: 10),
              const Text(
                'سيتم حفظ نسخة أمان تلقائية على الجهاز قبل استبدال البيانات الحالية.',
                style: TextStyle(fontSize: 12, color: AppColors.amber),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(S.cancel),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('تأكيد الاسترجاع'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        final safetyJson = await AppRepository.instance.exportBackupJson();
        final dir = await getApplicationDocumentsDirectory();
        await File('${dir.path}/daftar_safety_before_restore.json')
            .writeAsString(safetyJson);

        await AppRepository.instance.restoreBackupJson(preview);
        await AppStateController.instance.loadFromDatabase();
        await _loadData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم استرجاع البيانات بنجاح'),
            backgroundColor: AppColors.primaryDark,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ملف غير صالح أو تعذّر الاسترجاع: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editSettingDialog({
    required String key,
    required String title,
    required String current,
    required String hint,
  }) async {
    final controller = TextEditingController(text: current);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(S.save),
          ),
        ],
      ),
    );
    if (saved == true) {
      await AppRepository.instance.setSetting(key, controller.text.trim());
      await _loadData();
    }
    controller.dispose();
  }

  Future<void> _configurePin() async {
    final hasPin = AppStateController.instance.hasPin;
    final ctrl = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.appLock),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hasPin
                  ? 'أدخل رمز PIN جديداً (4 إلى 6 أرقام) أو اختر إلغاء القفل.'
                  : 'أدخل رمز PIN (4 إلى 6 أرقام) لحماية بياناتك. يُخزن مشفّراً.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: '••••',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          if (hasPin)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'disable'),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text('إلغاء القفل'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: Text(S.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(S.save),
          ),
        ],
      ),
    );

    if (action == 'disable') {
      await AppRepository.instance.setSetting('pin_salt', '');
      await AppRepository.instance.setSetting('pin_hash', '');
      await AppRepository.instance.setSetting('pin_recovery_salt', '');
      await AppRepository.instance.setSetting('pin_recovery_hash', '');
      await AppStateController.instance.resetPinLockout();
      AppStateController.instance.setPinEnabled(false);
    } else if (action == 'save') {
      final pin = ctrl.text.trim();
      if (!SecurityService.isValidPinFormat(pin)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('الرمز يجب أن يكون من 4 إلى 6 أرقام'),
            ),
          );
        }
      } else {
        final salt = SecurityService.generateSalt();
        final hash = await SecurityService.hashPinAsync(pin, salt);
        final recoveryCode = SecurityService.generateRecoveryCode();
        final recoverySalt = SecurityService.generateSalt();
        final recoveryHash = await SecurityService.hashRecoveryCodeAsync(
          recoveryCode,
          recoverySalt,
        );

        await AppRepository.instance.setSetting('pin_salt', salt);
        await AppRepository.instance.setSetting('pin_hash', hash);
        await AppRepository.instance
            .setSetting('pin_recovery_salt', recoverySalt);
        await AppRepository.instance
            .setSetting('pin_recovery_hash', recoveryHash);
        await AppStateController.instance.resetPinLockout();
        AppStateController.instance.setPinEnabled(true);

        if (mounted) {
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('رمز الاسترجاع (يظهر مرة واحدة)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'اكتب هذا الرمز واحفظه في مكان آمن. لن يظهر مرة أخرى، وهو الطريقة الوحيدة لإعادة ضبط رمز PIN إذا نسيته دون فقدان بياناتك.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    recoveryCode,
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
                      Clipboard.setData(ClipboardData(text: recoveryCode));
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
        }
      }
    }
    ctrl.dispose();
  }

  Future<void> _selectOverdueGraceDay() async {
    final current = AppStateController.instance.overdueGraceDay;
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('يوم بداية احتساب التأخر'),
        children: [1, 3, 5, 7, 10, 15, 20]
            .map(
              (day) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, day),
                child: Row(
                  children: [
                    Icon(
                      day == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: day == current
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text('اليوم $day من كل شهر'),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      await AppStateController.instance.setOverdueGraceDay(chosen);
      if (mounted) setState(() {});
    }
  }

  Future<void> _selectLockTimeout() async {
    final current = AppStateController.instance.lockTimeoutSeconds;
    const options = [
      (15, '15 ثانية'),
      (30, '30 ثانية'),
      (60, 'دقيقة واحدة'),
      (120, 'دقيقتان'),
      (300, '5 دقائق'),
    ];
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('مهلة القفل التلقائي'),
        children: options
            .map(
              (opt) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, opt.$1),
                child: Row(
                  children: [
                    Icon(
                      opt.$1 == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: opt.$1 == current
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(opt.$2),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      await AppStateController.instance.setLockTimeoutSeconds(chosen);
      if (mounted) setState(() {});
    }
  }

  Future<void> _showPrivacyPolicy() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PrivacyPolicyScreen(requireAcceptance: false),
      ),
    );
  }

  Future<void> _openTemplatesEditor() async {
    final templates = await AppRepository.instance.getMessageTemplates();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _TemplatesEditorSheet(templates: templates),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateController.instance;

    return Scaffold(
      appBar: AppBar(title: Text(S.settingsTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                if (_demoModeActive) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.amberLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.amber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.science_outlined,
                                color: AppColors.amber, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'أنت في الوضع التجريبي',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.amber,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.danger,
                          ),
                          onPressed: _exitDemoMode,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('الخروج من الوضع التجريبي'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              width: 44,
                              height: 44,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'بياناتك آمنة دون إنترنت',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                Text(
                                  _formatLastBackup(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _StatChip(
                            value: '${_counts['groups']}',
                            label: S.navGroups,
                          ),
                          const SizedBox(width: 6),
                          _StatChip(
                            value: '${_counts['students']}',
                            label: 'تلميذ',
                          ),
                          const SizedBox(width: 6),
                          _StatChip(
                            value: '${_counts['payments']}',
                            label: 'دفع',
                          ),
                          const SizedBox(width: 6),
                          _StatChip(
                            value: '${_counts['expenses'] ?? 0}',
                            label: S.expenses,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'إدارة النسخ الاحتياطي',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Builder(
                          builder: (btnCtx) => ElevatedButton.icon(
                            onPressed: _busy ? null : () => _exportBackup(btnCtx),
                            icon: const Icon(Icons.download_outlined),
                            label: Text(
                              'تصدير نسخة احتياطية كاملة (JSON)',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _importBackup,
                          icon: const Icon(Icons.upload_outlined),
                          label: Text(
                            'استرجاع البيانات من نسخة احتياطية',
                          ),
                        ),
                        if (AppPlatform.isDesktop) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () => DesktopFileService.openDocumentsFolder(
                                      context,
                                    ),
                            icon: const Icon(Icons.folder_open_outlined),
                            label: const Text('فتح مجلد الملفات والنسخ'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(
                          'الاسم الكامل للأستاذ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          _teacherName.isEmpty
                              ? 'غير محدد'
                              : _teacherName,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _editSettingDialog(
                          key: 'teacher_name',
                          title: 'اسم الأستاذ',
                          current: _teacherName,
                          hint: 'مثال: الأستاذ يوسف بن علي',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.school_outlined),
                        title: Text(
                          'اسم المركز / المؤسسة',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          _centerName.isEmpty
                              ? 'اختياري — يظهر في تقارير PDF'
                              : _centerName,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _editSettingDialog(
                          key: 'center_name',
                          title: 'اسم المركز',
                          current: _centerName,
                          hint: 'مثال: مركز النجاح للدروس الخصوصية',
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_outline),
                        title: Text(
                          S.appLock,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          state.hasPin ? 'مفعّل (مشفّر)' : 'غير مفعّل',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _configurePin,
                      ),
                      if (_biometricAvailable) ...[
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(Icons.fingerprint),
                          title: const Text(
                            'الفتح بالبصمة / الوجه',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            state.hasPin
                                ? 'يُطلب بعد القفل أو العودة من الخلفية'
                                : 'يتطلب إنشاء رمز PIN أولاً',
                          ),
                          value: state.biometricEnabled,
                          onChanged: _toggleBiometric,
                        ),
                      ],
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.timer_outlined),
                        title: const Text(
                          'مهلة القفل التلقائي',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          state.lockTimeoutSeconds >= 60
                              ? '${state.lockTimeoutSeconds ~/ 60} دقيقة'
                              : '${state.lockTimeoutSeconds} ثانية',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _selectLockTimeout,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.event_busy_outlined),
                        title: const Text(
                          'يوم بداية احتساب التأخر',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('اليوم ${state.overdueGraceDay} من كل شهر'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _selectOverdueGraceDay,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.message_outlined),
                        title: Text(
                          'قوالب رسائل WhatsApp وSMS',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '6 قوالب جاهزة وقابلة للتعديل',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openTemplatesEditor,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.picture_as_pdf_outlined),
                        title: Text(
                          S.reportsTitle,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ReportsScreen(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        secondary:
                            const Icon(Icons.notifications_none_outlined),
                        title: Text(
                          'تنبيه النسخ الاحتياطي الأسبوعي',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        value: _weeklyReminder,
                        onChanged: (val) async {
                          setState(() => _weeklyReminder = val);
                          await AppRepository.instance.setSetting(
                            'weekly_backup_reminder',
                            val ? '1' : '0',
                          );
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: Text(
                          'سياسة الخصوصية',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _showPrivacyPolicy,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.3),
                    ),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.delete_forever_outlined,
                      color: AppColors.danger,
                    ),
                    title: const Text(
                      'حذف كل البيانات',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger,
                      ),
                    ),
                    subtitle: const Text(
                      'يمسح جميع التلاميذ والأفواج والحصص والمدفوعات والمصاريف نهائياً',
                      style: TextStyle(fontSize: 12),
                    ),
                    enabled: !_busy,
                    onTap: _confirmDeleteAllData,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Daftar Al Ustadh – دفتر الأستاذ • v1.0.0\n100% Offline • SQLite v3',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String value;
  final String label;

  const _StatChip({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplatesEditorSheet extends StatefulWidget {
  final List templates;

  const _TemplatesEditorSheet({required this.templates});

  @override
  State<_TemplatesEditorSheet> createState() => _TemplatesEditorSheetState();
}

class _TemplatesEditorSheetState extends State<_TemplatesEditorSheet> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    for (final t in widget.templates) {
      _controllers[t.key as String] =
          TextEditingController(text: t.body as String);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    for (final entry in _controllers.entries) {
      await AppRepository.instance
          .updateMessageTemplate(entry.key, entry.value.text.trim());
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ قوالب الرسائل')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تعديل قوالب رسائل الأولياء',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'المتغيرات: {parent_name}, {student_name}, {group_name}, {teacher_name}, {month}, {amount}, {sessions_count}, {date}, {due_date}',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...widget.templates.map((t) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _controllers[t.key as String],
                  maxLines: 3,
                  decoration: InputDecoration(labelText: t.title as String),
                ),
              );
            }),
            ElevatedButton(
              onPressed: _saveAll,
              child: const Text('حفظ القوالب'),
            ),
          ],
        ),
      ),
    );
  }
}
