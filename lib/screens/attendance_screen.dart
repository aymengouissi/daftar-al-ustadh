import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class AttendanceScreen extends StatefulWidget {
  final GroupModel? initialGroup;

  const AttendanceScreen({super.key, this.initialGroup});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  List<GroupModel> _groups = [];
  GroupModel? _selectedGroup;
  DateTime _selectedDate = DateTime.now();
  List<AttendanceRowView> _rows = [];
  bool _loading = true;
  bool _saving = false;

  String get _dateIso {
    final m = _selectedDate.month.toString().padLeft(2, '0');
    final d = _selectedDate.day.toString().padLeft(2, '0');
    return '${_selectedDate.year}-$m-$d';
  }

  String get _shortDateLabel {
    const weekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final wd = weekdays[_selectedDate.weekday - 1];
    return '$wd ${_selectedDate.day}/${_selectedDate.month}';
  }

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _loading = true);
    final groups = await AppRepository.instance.getActiveGroups();
    GroupModel? initial;
    if (widget.initialGroup != null) {
      initial = groups.firstWhere(
        (g) => g.id == widget.initialGroup!.id,
        orElse: () => groups.isNotEmpty ? groups.first : widget.initialGroup!,
      );
    } else if (groups.isNotEmpty) {
      initial = groups.first;
    }

    _groups = groups;
    _selectedGroup = initial;
    if (initial != null) {
      _rows = await AppRepository.instance.loadAttendanceRows(initial, _dateIso);
    } else {
      _rows = [];
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _reloadRows() async {
    if (_selectedGroup == null) return;
    setState(() => _loading = true);
    final rows = await AppRepository.instance
        .loadAttendanceRows(_selectedGroup!, _dateIso);
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _reloadRows();
    }
  }

  void _markAllPresent() {
    setState(() {
      for (final row in _rows) {
        row.status = AttendanceStatus.present;
      }
    });
  }

  int get _presentCount =>
      _rows.where((r) => r.status == AttendanceStatus.present).length;
  int get _absentCount =>
      _rows.where((r) => r.status == AttendanceStatus.absent).length;
  int get _excusedCount =>
      _rows.where((r) => r.status == AttendanceStatus.excused).length;

  int get _sessionCollected {
    int total = 0;
    for (final row in _rows) {
      if (row.studentView.effectiveMode == PaymentMode.perSession &&
          !row.studentView.isExempt &&
          row.status == AttendanceStatus.present &&
          row.paidForThisSession) {
        total += row.studentView.effectivePrice;
      }
    }
    return total;
  }

  Future<void> _save() async {
    if (_selectedGroup == null || _rows.isEmpty) return;
    setState(() => _saving = true);
    final now = TimeOfDay.now();
    final timeText =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    await AppRepository.instance.saveAttendanceAndSessionPayments(
      group: _selectedGroup!,
      dateIso: _dateIso,
      timeText: timeText,
      rows: _rows,
    );

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ الحضور والمدفوعات بنجاح'),
        backgroundColor: AppColors.primaryDark,
      ),
    );
    await _reloadRows();
  }

  @override
  Widget build(BuildContext context) {
    final g = _selectedGroup;
    final showBottomBar = g != null && _rows.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تسجيل الحضور',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (g != null)
                              Text(
                                '${g.name} • ${g.defaultPaymentMode.label} (${AppFormatters.formatDzd(g.defaultPrice)})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.infoLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _shortDateLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.info,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_groups.length > 1) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedGroup?.id,
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: 'اختر الفوج',
                      ),
                      items: _groups
                          .map(
                            (grp) => DropdownMenuItem(
                              value: grp.id,
                              child: Text(grp.name),
                            ),
                          )
                          .toList(),
                      onChanged: (id) async {
                        if (id == null) return;
                        setState(() {
                          _selectedGroup =
                              _groups.firstWhere((grp) => grp.id == id);
                        });
                        await _reloadRows();
                      },
                    ),
                  ],
                  if (showBottomBar) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _MiniCountPill(
                          label: 'حاضر: $_presentCount',
                          bg: AppColors.successLight,
                          fg: AppColors.success,
                        ),
                        const SizedBox(width: 6),
                        _MiniCountPill(
                          label: 'غائب: $_absentCount',
                          bg: AppColors.dangerLight,
                          fg: AppColors.danger,
                        ),
                        const SizedBox(width: 6),
                        _MiniCountPill(
                          label: 'مبرّر: $_excusedCount',
                          bg: AppColors.amberLight,
                          fg: AppColors.amber,
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: _markAllPresent,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check,
                                  size: 14,
                                  color: AppColors.primaryDark,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'تحضير الجميع',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _groups.isEmpty
                      ? const _EmptyAttendanceHint(
                          title: 'لا توجد أفواج نشطة بعد',
                          subtitle: 'أنشئ فوجاً من تبويب «الأفواج» لتبدأ تسجيل الحضور.',
                        )
                      : _rows.isEmpty
                          ? const _EmptyAttendanceHint(
                              title: 'لا يوجد تلاميذ في هذا الفوج',
                              subtitle: 'أضف تلاميذ داخل الفوج أولاً لتظهر أسماؤهم هنا.',
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                              itemCount: _rows.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final row = _rows[index];
                                return _AttendanceStudentCard(
                                  row: row,
                                  onStatusChanged: (st) {
                                    setState(() {
                                      row.status = st;
                                      if (st != AttendanceStatus.present) {
                                        row.paidForThisSession = false;
                                      }
                                    });
                                  },
                                  onTogglePaid: () {
                                    setState(() {
                                      row.paidForThisSession =
                                          !row.paidForThisSession;
                                    });
                                  },
                                );
                              },
                            ),
            ),
            if (showBottomBar)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    if (g.defaultPaymentMode == PaymentMode.perSession ||
                        _sessionCollected > 0) ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'مقبوض الحصة',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            AppFormatters.formatDzd(_sessionCollected),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: Text(
                          _saving
                              ? 'جاري الحفظ...'
                              : 'حفظ الحصة والمدفوعات',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceStudentCard extends StatelessWidget {
  final AttendanceRowView row;
  final ValueChanged<AttendanceStatus> onStatusChanged;
  final VoidCallback onTogglePaid;

  const _AttendanceStudentCard({
    required this.row,
    required this.onStatusChanged,
    required this.onTogglePaid,
  });

  @override
  Widget build(BuildContext context) {
    final sv = row.studentView;
    final isPerSession =
        sv.effectiveMode == PaymentMode.perSession && !sv.isExempt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sv.student.fullName,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _StatusToggleButton(
                  label: 'حاضر',
                  selected: row.status == AttendanceStatus.present,
                  selectedColor: AppColors.success,
                  onTap: () => onStatusChanged(AttendanceStatus.present),
                ),
                _StatusToggleButton(
                  label: 'متأخر',
                  selected: row.status == AttendanceStatus.late,
                  selectedColor: AppColors.info,
                  onTap: () => onStatusChanged(AttendanceStatus.late),
                ),
                _StatusToggleButton(
                  label: 'غائب',
                  selected: row.status == AttendanceStatus.absent,
                  selectedColor: AppColors.danger,
                  onTap: () => onStatusChanged(AttendanceStatus.absent),
                ),
                _StatusToggleButton(
                  label: 'مبرّر',
                  selected: row.status == AttendanceStatus.excused,
                  selectedColor: AppColors.amber,
                  onTap: () => onStatusChanged(AttendanceStatus.excused),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (row.status == AttendanceStatus.absent)
              const Text(
                'لا يُحتسب رسوم الحصة',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              )
            else if (row.status == AttendanceStatus.excused)
              const Text(
                'غياب مبرّر بإشعار الولي',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              )
            else if (sv.isExempt)
              const Text(
                'تلميذ معفى من الدفع',
                style: TextStyle(fontSize: 12, color: AppColors.amber),
              )
            else if (isPerSession)
              Row(
                children: [
                  if (!row.paidForThisSession && row.priorUnpaidSessions > 0)
                    Expanded(
                      child: Text(
                        'غير مدفوع (${row.priorUnpaidSessions} حصص: ${AppFormatters.formatDzd(row.priorUnpaidSessions * sv.effectivePrice)})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  InkWell(
                    onTap: onTogglePaid,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: row.paidForThisSession
                            ? AppColors.successLight
                            : AppColors.amberLight,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (row.paidForThisSession) ...[
                            const Icon(
                              Icons.check,
                              size: 14,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            row.paidForThisSession
                                ? 'مدفوع ${AppFormatters.formatDzd(sv.effectivePrice)}'
                                : 'تسجيل دفع ${AppFormatters.formatDzd(sv.effectivePrice)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: row.paidForThisSession
                                  ? AppColors.success
                                  : AppColors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else
              Text(
                sv.isOverdue
                    ? 'اشتراك شهري • غير مدفوع (${AppFormatters.formatDzd(sv.remainingAmount)})'
                    : 'اشتراك شهري • منتظم',
                style: TextStyle(
                  fontSize: 12,
                  color: sv.isOverdue ? AppColors.danger : AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusToggleButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _StatusToggleButton({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? selectedColor : AppColors.neutralLight,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniCountPill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _MiniCountPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _EmptyAttendanceHint extends StatelessWidget {
  final String title;
  final String subtitle;

  const _EmptyAttendanceHint({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.fact_check_outlined,
              size: 46,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
