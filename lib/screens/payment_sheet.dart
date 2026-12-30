import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Future<bool?> showRecordPaymentSheet(
  BuildContext context, {
  required GroupModel group,
  required EnrolledStudentView studentView,
  String? monthKey,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _RecordPaymentSheet(
      group: group,
      studentView: studentView,
      monthKey: monthKey ?? AppFormatters.currentMonthKey(),
    ),
  );
}

class _RecordPaymentSheet extends StatefulWidget {
  final GroupModel group;
  final EnrolledStudentView studentView;
  final String monthKey;

  const _RecordPaymentSheet({
    required this.group,
    required this.studentView,
    required this.monthKey,
  });

  @override
  State<_RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<_RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final suggested = widget.studentView.remainingAmount > 0
        ? widget.studentView.remainingAmount
        : widget.studentView.effectivePrice;
    _amountController = TextEditingController(text: suggested.toString());
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final amount =
        int.tryParse(_amountController.text.replaceAll(' ', '')) ?? 0;

    if (widget.studentView.effectiveMode == PaymentMode.monthly) {
      await AppRepository.instance.recordMonthlyPaymentAllocated(
        enrollmentId: widget.studentView.enrollment.id!,
        amount: amount,
        monthlyPrice: widget.studentView.effectivePrice,
        startMonthKey: widget.monthKey,
        fallbackMonthKey: widget.monthKey,
        note: _noteController.text,
      );
    } else {
      await AppRepository.instance.recordPayment(
        enrollmentId: widget.studentView.enrollment.id!,
        amount: amount,
        paymentType: widget.studentView.effectiveMode,
        monthKey: widget.monthKey,
        note: _noteController.text,
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sv = widget.studentView;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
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
            const SizedBox(height: 16),
            const Text(
              'تسجيل دفعة جديدة',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '${sv.student.fullName} • ${widget.group.name}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      sv.isSessionCycle
                          ? 'الشهر ${sv.dueCycles} • الحصص: ${sv.cycleCompletedSessions}/${sv.cycleTargetSessions}'
                          : 'الشهر: ${AppFormatters.formatMonthKey(widget.monthKey)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  Text(
                    'المتبقي: ${AppFormatters.formatDzd(sv.remainingAmount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'المبلغ المدفوع (د.ج)',
                suffixText: 'د.ج',
                helperText: 'يمكنك إدخال دفعة جزئية وسيُحسب المتبقي تلقائياً.',
              ),
              validator: (v) {
                final parsed = int.tryParse((v ?? '').replaceAll(' ', ''));
                if (parsed == null || parsed <= 0) {
                  return 'أدخل مبلغاً صحيحاً';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                hintText: 'مثال: دفعة أولى',
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(_saving ? 'جاري التسجيل...' : 'تأكيد تسجيل الدفع'),
            ),
          ],
        ),
      ),
    );
  }
}
