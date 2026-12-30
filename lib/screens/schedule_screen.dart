import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

enum _CalendarMode { daily, weekly, monthly }

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  _CalendarMode _mode = _CalendarMode.daily;
  DateTime _focusedDate = DateTime.now();
  List<SessionWithGroupView> _sessions = [];
  List<GroupModel> _groups = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  (String, String) _dateRange() {
    switch (_mode) {
      case _CalendarMode.daily:
        final d = AppFormatters.toIsoDate(_focusedDate);
        return (d, d);
      case _CalendarMode.weekly:
        final start =
            _focusedDate.subtract(Duration(days: _focusedDate.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return (AppFormatters.toIsoDate(start), AppFormatters.toIsoDate(end));
      case _CalendarMode.monthly:
        final start = DateTime(_focusedDate.year, _focusedDate.month, 1);
        final end = DateTime(_focusedDate.year, _focusedDate.month + 1, 0);
        return (AppFormatters.toIsoDate(start), AppFormatters.toIsoDate(end));
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final (start, end) = _dateRange();
    final sessions =
        await AppRepository.instance.getSessionsForRange(start, end);
    final groups = await AppRepository.instance.getActiveGroups();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _groups = groups;
      _loading = false;
    });
  }

  void _shiftPeriod(int delta) {
    setState(() {
      _focusedDate = switch (_mode) {
        _CalendarMode.daily => _focusedDate.add(Duration(days: delta)),
        _CalendarMode.weekly => _focusedDate.add(Duration(days: delta * 7)),
        _CalendarMode.monthly =>
          DateTime(_focusedDate.year, _focusedDate.month + delta, 1),
      };
    });
    _load();
  }

  String _periodLabel() {
    final (start, end) = _dateRange();
    return switch (_mode) {
      _CalendarMode.daily => start,
      _CalendarMode.weekly => '$start  →  $end',
      _CalendarMode.monthly =>
        AppFormatters.formatMonthKey(AppFormatters.currentMonthKey(_focusedDate)),
    };
  }

  Future<void> _openSessionForm({SessionModel? existing}) async {
    if (_groups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'أنشئ فوجاً أولاً قبل إضافة حصة',
          ),
        ),
      );
      return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SessionFormSheet(
        groups: _groups,
        initialDate: AppFormatters.toIsoDate(_focusedDate),
        existing: existing,
      ),
    );
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _confirmDelete(SessionModel s) async {
    if (s.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف الحصة؟'),
        content: Text(
          'يمكنك تغيير حالتها إلى "ملغاة" بدلاً من حذفها للاحتفاظ بالسجل.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(S.delete),
          ),
        ],
      ),
    );
    if (ok == true) {
      await AppRepository.instance.deleteSession(s.id!);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final completedCount = _sessions
        .where((s) => s.session.status == SessionStatus.completed)
        .length;
    final cancelledCount = _sessions
        .where((s) => s.session.status == SessionStatus.cancelled)
        .length;

    return Scaffold(
      appBar: AppBar(title: Text(S.schedule)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSessionForm(),
        icon: const Icon(Icons.add),
        label: Text(S.addSession),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                SegmentedButton<_CalendarMode>(
                  segments: [
                    ButtonSegment(
                      value: _CalendarMode.daily,
                      label: Text(S.daily),
                    ),
                    ButtonSegment(
                      value: _CalendarMode.weekly,
                      label: Text(S.weekly),
                    ),
                    ButtonSegment(
                      value: _CalendarMode.monthly,
                      label: Text(S.monthly),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (sel) {
                    setState(() => _mode = sel.first);
                    _load();
                  },
                ),
                const SizedBox(height: 10),
                Card(
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _shiftPeriod(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          _periodLabel(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shiftPeriod(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Chip(
                      label: Text(
                        '${'الإجمالي'}: ${_sessions.length}',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Chip(
                      label: Text(
                        '${S.statusCompleted}: $completedCount',
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (cancelledCount > 0)
                      Chip(
                        label: Text(
                          '${S.statusCancelled}: $cancelledCount',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _sessions.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد حصص في هذه الفترة',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: _sessions.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final item = _sessions[i];
                          final s = item.session;
                          final (bg, fg) = switch (s.status) {
                            SessionStatus.completed =>
                              (AppColors.successLight, AppColors.success),
                            SessionStatus.scheduled =>
                              (AppColors.infoLight, AppColors.info),
                            SessionStatus.postponed =>
                              (AppColors.amberLight, AppColors.amber),
                            SessionStatus.cancelled =>
                              (AppColors.dangerLight, AppColors.danger),
                          };
                          final timeLabel = s.endTime.isNotEmpty
                              ? '${s.sessionTime} - ${s.endTime}'
                              : s.sessionTime;
                          return Card(
                            child: ListTile(
                              title: Text(
                                '${item.group.name}${s.subject.isNotEmpty ? ' • ${s.subject}' : ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${s.sessionDate} • $timeLabel'),
                                  if (s.note.isNotEmpty) Text(s.note),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      s.status.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    onPressed: () => _confirmDelete(s),
                                  ),
                                ],
                              ),
                              onTap: () => _openSessionForm(existing: s),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _SessionFormSheet extends StatefulWidget {
  final List<GroupModel> groups;
  final String initialDate;
  final SessionModel? existing;

  const _SessionFormSheet({
    required this.groups,
    required this.initialDate,
    this.existing,
  });

  @override
  State<_SessionFormSheet> createState() => _SessionFormSheetState();
}

class _SessionFormSheetState extends State<_SessionFormSheet> {
  late int _groupId;
  late TextEditingController _dateCtrl;
  late TextEditingController _startCtrl;
  late TextEditingController _endCtrl;
  late TextEditingController _subjectCtrl;
  late TextEditingController _noteCtrl;
  late SessionStatus _status;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _groupId = e?.groupId ?? widget.groups.first.id!;
    _dateCtrl = TextEditingController(text: e?.sessionDate ?? widget.initialDate);
    _startCtrl = TextEditingController(text: e?.sessionTime ?? '17:00');
    _endCtrl = TextEditingController(text: e?.endTime ?? '18:30');
    _subjectCtrl = TextEditingController(
      text: e?.subject ?? widget.groups.first.subject,
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _status = e?.status ?? SessionStatus.scheduled;
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _subjectCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final session = SessionModel(
      id: widget.existing?.id,
      groupId: _groupId,
      sessionDate: _dateCtrl.text.trim(),
      sessionTime: _startCtrl.text.trim(),
      endTime: _endCtrl.text.trim(),
      status: _status,
      subject: _subjectCtrl.text.trim(),
      note: _noteCtrl.text.trim(),
    );
    await AppRepository.instance.saveSession(session);
    if (!mounted) return;
    Navigator.of(context).pop(true);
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
            Text(
              widget.existing == null
                  ? 'إضافة حصة جديدة'
                  : 'تعديل الحصة',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _groupId,
              decoration: InputDecoration(labelText: 'الفوج'),
              items: widget.groups
                  .map(
                    (g) => DropdownMenuItem(value: g.id, child: Text(g.name)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _groupId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dateCtrl,
              decoration: InputDecoration(
                labelText: 'التاريخ (YYYY-MM-DD)',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_today),
                  onPressed: () async {
                    final parsed =
                        DateTime.tryParse(_dateCtrl.text) ?? DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: parsed,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      _dateCtrl.text = AppFormatters.toIsoDate(picked);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _startCtrl,
                    decoration: InputDecoration(
                      labelText: 'البداية (HH:mm)',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _endCtrl,
                    decoration: InputDecoration(
                      labelText: 'النهاية (HH:mm)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subjectCtrl,
              decoration: InputDecoration(labelText: 'المادة'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<SessionStatus>(
              initialValue: _status,
              decoration:
                  InputDecoration(labelText: 'حالة الحصة'),
              items: SessionStatus.values
                  .map(
                    (st) => DropdownMenuItem(value: st, child: Text(st.label)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration:
                  InputDecoration(labelText: 'ملاحظات الحصة'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _save,
              child: Text(S.save),
            ),
          ],
        ),
      ),
    );
  }
}
