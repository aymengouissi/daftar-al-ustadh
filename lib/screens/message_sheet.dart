import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/contact_launcher.dart';
import '../data/app_repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Future<void> showReadyMessageSheet(
  BuildContext context, {
  required GroupModel group,
  required EnrolledStudentView studentView,
  String? monthKey,
  String initialTemplateKey = 'monthly_reminder',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ReadyMessageSheet(
      group: group,
      studentView: studentView,
      monthKey: monthKey ?? AppFormatters.currentMonthKey(),
      initialTemplateKey: initialTemplateKey,
    ),
  );
}

class _ReadyMessageSheet extends StatefulWidget {
  final GroupModel group;
  final EnrolledStudentView studentView;
  final String monthKey;
  final String initialTemplateKey;

  const _ReadyMessageSheet({
    required this.group,
    required this.studentView,
    required this.monthKey,
    required this.initialTemplateKey,
  });

  @override
  State<_ReadyMessageSheet> createState() => _ReadyMessageSheetState();
}

class _ReadyMessageSheetState extends State<_ReadyMessageSheet> {
  final TextEditingController _messageController = TextEditingController();
  List<MessageTemplateModel> _templates = [];
  String _selectedKey = 'monthly_reminder';
  String _teacherName = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedKey = widget.initialTemplateKey;
    _loadTemplates();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    final templates = await AppRepository.instance.getMessageTemplates();
    final teacherName =
        await AppRepository.instance.getSetting('teacher_name');
    if (!mounted) return;
    setState(() {
      _templates = templates;
      _teacherName = teacherName;
      _loading = false;
    });
    _applyTemplate(_selectedKey);
  }

  String _renderTemplate(String raw) {
    final sv = widget.studentView;
    final today = DateTime.now();
    final dateStr =
        '${today.day.toString().padLeft(2, '0')}/${today.month.toString().padLeft(2, '0')}/${today.year}';
    var text = raw
        .replaceAll('{parent_name}', sv.student.parentName)
        .replaceAll('{student_name}', sv.student.fullName)
        .replaceAll('{group_name}', widget.group.name)
        .replaceAll('{month}', AppFormatters.formatMonthKey(widget.monthKey))
        .replaceAll(
          '{amount}',
          AppFormatters.formatDzd(
            sv.remainingAmount > 0 ? sv.remainingAmount : sv.effectivePrice,
          ),
        )
        .replaceAll(
          '{sessions_count}',
          sv.unpaidSessionsCount > 0 ? sv.unpaidSessionsCount.toString() : '1',
        )
        .replaceAll('{date}', dateStr)
        .replaceAll('{due_date}', dateStr)
        .replaceAll('{teacher_name}', _teacherName.trim());
    if (_teacherName.trim().isNotEmpty && !raw.contains('{teacher_name}')) {
      text = '$text\n${_teacherName.trim()}';
    }
    return text;
  }

  void _applyTemplate(String key) {
    final match = _templates.where((t) => t.key == key).toList();
    if (match.isEmpty) return;
    setState(() {
      _selectedKey = key;
      _messageController.text = _renderTemplate(match.first.body);
    });
  }

  Future<void> _sendWhatsApp() async {
    final uri = AppFormatters.buildWhatsAppUri(
      widget.studentView.student.parentPhone,
      _messageController.text,
    );
    if (uri != null) {
      await launchContact(context, uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _sendSms() async {
    final uri = AppFormatters.buildSmsUri(
      widget.studentView.student.parentPhone,
      _messageController.text,
    );
    if (uri != null) {
      await launchContact(context, uri);
    }
  }

  Future<void> _copyMessage() async {
    await Clipboard.setData(ClipboardData(text: _messageController.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ الرسالة')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final phone = widget.studentView.student.parentPhone;
    final waDigits = AppFormatters.toWhatsAppDigits(phone) ?? phone;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'رسالة جاهزة للولي',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.studentView.student.parentName} • ${AppFormatters.formatPhoneDisplay(phone)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'اختر قالب الرسالة:',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TemplatePill(
                  label: 'تذكير شهري',
                  selected: _selectedKey == 'monthly_reminder',
                  onTap: () => _applyTemplate('monthly_reminder'),
                ),
                _TemplatePill(
                  label: 'حصص متأخرة',
                  selected: _selectedKey == 'sessions_reminder',
                  onTap: () => _applyTemplate('sessions_reminder'),
                ),
                _TemplatePill(
                  label: 'إشعار غياب',
                  selected: _selectedKey == 'absence_notice',
                  onTap: () => _applyTemplate('absence_notice'),
                ),
                _TemplatePill(
                  label: 'تذكير بالدين',
                  selected: _selectedKey == 'debt_reminder',
                  onTap: () => _applyTemplate('debt_reminder'),
                ),
                _TemplatePill(
                  label: 'موعد الحصة',
                  selected: _selectedKey == 'session_reminder',
                  onTap: () => _applyTemplate('session_reminder'),
                ),
                _TemplatePill(
                  label: 'تأكيد الدفع',
                  selected: _selectedKey == 'payment_confirmation',
                  onTap: () => _applyTemplate('payment_confirmation'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'معاينة الرسالة (يمكنك التعديل قبل الإرسال):',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: _loading ? null : () => _applyTemplate(_selectedKey),
                  child: const Text('استعادة القالب'),
                ),
              ],
            ),
            TextField(
              controller: _messageController,
              maxLines: 5,
              decoration: InputDecoration(
                fillColor: AppColors.background,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.sms_outlined,
                    size: 18,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SMS يعمل دون إنترنت. زر واتساب يفتح المحادثة بالرقم +$waDigits لتراجعه وتضغط إرسال بنفسك.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.info,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _sendWhatsApp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.whatsapp,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.chat),
              label: const Text('إرسال عبر واتساب'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _sendSms,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.info,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.sms),
                    label: const Text('إرسال SMS (دون نت)'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _copyMessage,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.copy),
                  label: const Text('نسخ'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplatePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TemplatePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
