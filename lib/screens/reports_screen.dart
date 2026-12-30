import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../services/desktop_file_service.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _busy = false;
  late String _monthKey;
  late int _year;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthKey = AppFormatters.currentMonthKey(now);
    _year = now.year;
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

  Future<void> _exportReport(
    BuildContext originContext,
    String format,
    Future<ReportTableData> Function() builder,
  ) async {
    final sharePositionOrigin = _computeShareOrigin(originContext);
    setState(() => _busy = true);
    try {
      final data = await builder();
      final teacherName =
          await AppRepository.instance.getSetting('teacher_name');
      final centerName = await AppRepository.instance.getSetting('center_name');

      final file = switch (format) {
        'csv' => await ExportService.generateCsvFile(data),
        'xls' => await ExportService.generateExcelFile(data),
        _ => await ExportService.generatePdfFile(
            data: data,
            teacherName: teacherName,
            centerName: centerName,
            isRtl: true,
          ),
      };

      final ext = switch (format) {
        'csv' => 'csv',
        'xls' => 'xls',
        _ => 'pdf',
      };
      if (!mounted) return;
      await DesktopFileService.saveOrShareFile(
        context,
        file: file,
        dialogTitle: 'حفظ ${data.title}',
        shareText: data.title,
        allowedExtensions: [ext],
        sharePositionOrigin: sharePositionOrigin,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ أثناء التصدير: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<ReportTableData> _buildStudentsReport() async {
    final students =
        await AppRepository.instance.getAllStudents(includeArchived: true);
    return ReportTableData(
      title: 'تقرير التلاميذ',
      subtitle: 'العدد الإجمالي: ${students.length}',
      fileBaseName: 'students_report',
      headers: ['الاسم', 'المستوى', 'الولي', 'الهاتف', 'الحالة'],
      rows: students
          .map((s) => [
                s.fullName,
                s.level,
                s.parentName,
                s.parentPhone,
                s.isArchived ? 'مؤرشف' : 'نشط',
              ])
          .toList(),
    );
  }

  Future<ReportTableData> _buildStudentStatementsReport() async {
    final students =
        await AppRepository.instance.getAllStudents(includeArchived: true);
    final rows = <List<String>>[];
    int totalPaidAll = 0;
    int totalDebtAll = 0;
    for (final s in students) {
      final profile = await AppRepository.instance.getStudentProfile(s.id!);
      totalPaidAll += profile.totalPaid;
      totalDebtAll += profile.totalDebtCurrentMonth;
      rows.add([
        s.fullName,
        '${profile.groups.length}',
        AppFormatters.formatDzd(profile.totalPaid),
        AppFormatters.formatDzd(profile.totalDebtCurrentMonth),
        '${(profile.attendanceRate * 100).round()}%',
      ]);
    }
    return ReportTableData(
      title: 'كشف الحساب المالي للتلاميذ',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'students_statement',
      headers: ['التلميذ', 'الأفواج', 'المدفوع', 'الدين الحالي', 'نسبة الحضور'],
      rows: rows,
      summaryLines: [
        'إجمالي المدفوعات: ${AppFormatters.formatDzd(totalPaidAll)}',
        'إجمالي الديون الحالية: ${AppFormatters.formatDzd(totalDebtAll)}',
      ],
    );
  }

  Future<ReportTableData> _buildAttendanceReport() async {
    final students =
        await AppRepository.instance.getAllStudents(includeArchived: false);
    final rows = <List<String>>[];
    for (final s in students) {
      final profile = await AppRepository.instance.getStudentProfile(s.id!);
      rows.add([
        s.fullName,
        '${profile.presentCount}',
        '${profile.absentCount}',
        '${profile.lateCount}',
        '${(profile.attendanceRate * 100).round()}%',
      ]);
    }
    return ReportTableData(
      title: 'تقرير الحضور والغياب',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'attendance_report',
      headers: ['التلميذ', 'حضور', 'غياب', 'تأخر', 'النسبة'],
      rows: rows,
    );
  }

  Future<ReportTableData> _buildGroupsReport() async {
    final groups = await AppRepository.instance
        .getGroupSummaries(monthKey: _monthKey, includeArchived: true);
    return ReportTableData(
      title: 'تقرير الأفواج',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'groups_report',
      headers: ['الفوج', 'المادة', 'التلاميذ', 'المحصّل', 'المتوقع', 'الحالة'],
      rows: groups
          .map((g) => [
                g.group.name,
                g.group.subject,
                '${g.studentCount}',
                AppFormatters.formatDzd(g.collectedAmount),
                AppFormatters.formatDzd(g.expectedAmount),
                g.group.isArchived ? 'مؤرشف' : 'نشط',
              ])
          .toList(),
    );
  }

  Future<ReportTableData> _buildSubscriptionsReport() async {
    final groups =
        await AppRepository.instance.getActiveGroups();
    final rows = <List<String>>[];
    for (final g in groups) {
      final list = await AppRepository.instance
          .getStudentsForGroup(g, monthKey: _monthKey);
      for (final sv in list) {
        rows.add([
          sv.student.fullName,
          g.name,
          sv.effectiveMode.label,
          AppFormatters.formatDzd(sv.effectivePrice),
          AppFormatters.formatDzd(sv.paidThisMonth),
          sv.isExempt ? 'معفى' : (sv.isOverdue ? 'متأخر' : 'مدفوع'),
        ]);
      }
    }
    return ReportTableData(
      title: 'تقرير الاشتراكات',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'subscriptions_report',
      headers: ['التلميذ', 'الفوج', 'النظام', 'السعر', 'المدفوع', 'الحالة'],
      rows: rows,
    );
  }

  Future<ReportTableData> _buildDebtsReport() async {
    final overdue =
        await AppRepository.instance.getOverdueItems(monthKey: _monthKey);
    final total = overdue.fold<int>(0, (s, i) => s + i.remainingAmount);
    return ReportTableData(
      title: 'تقرير الديون والمتأخرات',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'debts_report',
      headers: ['التلميذ', 'الفوج', 'الولي', 'الهاتف', 'المبلغ المتبقي'],
      rows: overdue
          .map((i) => [
                i.studentView.student.fullName,
                i.group.name,
                i.studentView.student.parentName,
                i.studentView.student.parentPhone,
                AppFormatters.formatDzd(i.remainingAmount),
              ])
          .toList(),
      summaryLines: ['إجمالي الديون: ${AppFormatters.formatDzd(total)}'],
    );
  }

  Future<ReportTableData> _buildMonthlyFinanceReport() async {
    final s = await AppRepository.instance.getIncomeSummary(_monthKey);
    return ReportTableData(
      title: 'التقرير المالي الشهري',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'monthly_finance_$_monthKey',
      headers: ['الفوج', 'التلاميذ', 'المحصّل', 'المتبقي'],
      rows: s.groupSummaries
          .map((g) => [
                g.group.name,
                '${g.studentCount}',
                AppFormatters.formatDzd(g.collectedAmount),
                AppFormatters.formatDzd(
                  (g.expectedAmount - g.collectedAmount).clamp(0, 1 << 30),
                ),
              ])
          .toList(),
      summaryLines: [
        'المداخيل الفعلية: ${AppFormatters.formatDzd(s.totalCollected)}',
        'المصاريف الفعلية: ${AppFormatters.formatDzd(s.totalExpenses)}',
        'صافي الربح: ${AppFormatters.formatDzd(s.netProfit)}',
        'الديون غير المحصلة: ${AppFormatters.formatDzd(s.totalRemaining)}',
      ],
    );
  }

  Future<ReportTableData> _buildAnnualFinanceReport() async {
    final annual = await AppRepository.instance.getAnnualFinanceSummary(_year);
    return ReportTableData(
      title: 'التقرير المالي السنوي $_year',
      subtitle: 'المداخيل والمصاريف وصافي الأرباح الشهرية',
      fileBaseName: 'annual_finance_$_year',
      headers: ['الشهر', 'المداخيل', 'المصاريف', 'صافي الربح'],
      rows: annual.months
          .map((m) => [
                AppFormatters.formatMonthKey(m.monthKey),
                AppFormatters.formatDzd(m.amount),
                AppFormatters.formatDzd(m.expenses),
                AppFormatters.formatDzd(m.netProfit),
              ])
          .toList(),
      summaryLines: [
        'إجمالي المداخيل: ${AppFormatters.formatDzd(annual.totalCollected)}',
        'إجمالي المصاريف: ${AppFormatters.formatDzd(annual.totalExpenses)}',
        'صافي الربح السنوي: ${AppFormatters.formatDzd(annual.netProfit)}',
      ],
    );
  }

  Future<ReportTableData> _buildExpensesReport() async {
    final items = await AppRepository.instance.getExpensesForMonth(_monthKey);
    final total = items.fold<int>(0, (s, e) => s + e.amount);
    return ReportTableData(
      title: 'تقرير المصاريف',
      subtitle: AppFormatters.formatMonthKey(_monthKey),
      fileBaseName: 'expenses_report_$_monthKey',
      headers: ['المصروف', 'التصنيف', 'التاريخ', 'القيمة', 'ملاحظات'],
      rows: items
          .map((e) => [
                e.title,
                e.category.label,
                e.expenseDate,
                AppFormatters.formatDzd(e.amount),
                e.note,
              ])
          .toList(),
      summaryLines: ['إجمالي المصاريف: ${AppFormatters.formatDzd(total)}'],
    );
  }

  @override
  Widget build(BuildContext context) {
    final reports = [
      ('1. تقرير التلاميذ', Icons.people_outline, _buildStudentsReport),
      ('2. كشف الحساب المالي للتلميذ', Icons.receipt_long_outlined, _buildStudentStatementsReport),
      ('3. تقرير الحضور', Icons.event_available_outlined, _buildAttendanceReport),
      ('4. تقرير المجموعة', Icons.groups_outlined, _buildGroupsReport),
      ('5. تقرير الاشتراكات', Icons.card_membership_outlined, _buildSubscriptionsReport),
      ('6. تقرير الديون', Icons.error_outline, _buildDebtsReport),
      ('7. التقرير المالي الشهري', Icons.bar_chart_outlined, _buildMonthlyFinanceReport),
      ('8. التقرير المالي السنوي', Icons.calendar_view_month_outlined, _buildAnnualFinanceReport),
      ('9. تقرير المصاريف', Icons.trending_down_outlined, _buildExpensesReport),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(S.reportsTitle)),
      body: Stack(
        children: [
          ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final (title, icon, builder) = reports[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Builder(
                              builder: (btnCtx) => ElevatedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _exportReport(btnCtx, 'pdf', builder),
                                icon: const Icon(Icons.picture_as_pdf, size: 16),
                                label: const Text('PDF'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Builder(
                              builder: (btnCtx) => OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _exportReport(btnCtx, 'csv', builder),
                                icon: const Icon(Icons.table_chart_outlined,
                                    size: 16),
                                label: const Text('CSV'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Builder(
                              builder: (btnCtx) => OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _exportReport(btnCtx, 'xls', builder),
                                icon: const Icon(Icons.grid_on_outlined, size: 16),
                                label: const Text('Excel'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (_busy)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
