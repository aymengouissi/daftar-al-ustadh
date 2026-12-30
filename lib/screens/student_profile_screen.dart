import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/contact_launcher.dart';
import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class StudentProfileScreen extends StatefulWidget {
  final int studentId;

  const StudentProfileScreen({super.key, required this.studentId});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  StudentProfileData? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await AppRepository.instance.getStudentProfile(widget.studentId);
    if (!mounted) return;
    setState(() {
      _profile = data;
      _loading = false;
    });
  }

  Future<void> _toggleArchive() async {
    final s = _profile?.student;
    if (s?.id == null) return;
    final nextArchived = !s!.isArchived;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          nextArchived
              ? 'أرشفة التلميذ؟'
              : 'استعادة التلميذ؟',
        ),
        content: Text(
          nextArchived
              ? 'سيتم أرشفة ${s.fullName} مع الاحتفاظ بجميع سجلاته المالية والحضور بالكامل.'
              : 'سيعود ${s.fullName} إلى قائمة التلاميذ النشطين.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(nextArchived ? S.archive : S.restore),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await AppRepository.instance.archiveStudent(s.id!, archived: nextArchived);
      await _load();
    }
  }

  Future<void> _call(String phone) async {
    final normalized = AppFormatters.normalizeAlgerianPhone(phone) ?? phone;
    await launchContact(context, Uri(scheme: 'tel', path: normalized));
  }

  Future<void> _whatsapp(String phone, String studentName) async {
    final msg = 'السلام عليكم، تحية طيبة بخصوص التلميذ(ة) $studentName.';
    final uri = AppFormatters.buildWhatsAppUri(phone, msg);
    if (uri != null) {
      await launchContact(context, uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;

    return Scaffold(
      appBar: AppBar(
        title: Text('ملف التلميذ'),
        actions: [
          if (p != null)
            IconButton(
              tooltip: p.student.isArchived ? S.restore : S.archive,
              icon: Icon(
                p.student.isArchived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              onPressed: _toggleArchive,
            ),
        ],
      ),
      body: _loading || p == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: AppColors.primaryLight,
                            child: Text(
                              p.student.fullName.isNotEmpty
                                  ? p.student.fullName[0]
                                  : '؟',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            p.student.fullName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              if (p.student.level.isNotEmpty)
                                Chip(label: Text(p.student.level)),
                              Chip(
                                label: Text(
                                  p.student.isArchived
                                      ? 'مؤرشف'
                                      : 'نشط',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${'الولي'}: ${p.student.parentName} • ${AppFormatters.formatPhoneDisplay(p.student.parentPhone)}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          if (p.student.studentPhone?.isNotEmpty == true)
                            Text(
                              '${'هاتف التلميذ'}: ${AppFormatters.formatPhoneDisplay(p.student.studentPhone!)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          if (p.student.enrollmentDate.isNotEmpty)
                            Text(
                              '${'تاريخ التسجيل'}: ${p.student.enrollmentDate}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          if (p.student.notes.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              p.student.notes,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => _whatsapp(
                                  p.student.parentPhone,
                                  p.student.fullName,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.whatsapp,
                                ),
                                icon: const Icon(Icons.chat, size: 18),
                                label: const Text('WhatsApp'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () => _call(p.student.parentPhone),
                                icon: const Icon(Icons.phone, size: 18),
                                label: Text('اتصال'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatCard(
                          label: 'إجمالي المدفوع',
                          value: AppFormatters.formatDzd(p.totalPaid),
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStatCard(
                          label: 'الدين الحالي',
                          value:
                              AppFormatters.formatDzd(p.totalDebtCurrentMonth),
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStatCard(
                          label: 'نسبة الحضور',
                          value: '${(p.attendanceRate * 100).round()}%',
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'الأفواج المسجّل بها (${p.groups.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (p.groups.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text('غير مسجل في أي فوج'),
                      ),
                    )
                  else
                    ...p.groups.map(
                      (g) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.groups_outlined,
                              color: AppColors.primary,
                            ),
                            title: Text(
                              g.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${g.subject} • ${g.level}'),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'سجل المدفوعات (${p.payments.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (p.payments.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'لا توجد مدفوعات مسجلة',
                        ),
                      ),
                    )
                  else
                    ...p.payments.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.payments_outlined,
                              color: AppColors.success,
                            ),
                            title: Text(
                              AppFormatters.formatDzd(item.payment.amount),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              '${item.groupName} • ${item.payment.monthKey ?? item.payment.paidAt.split('T').first}',
                            ),
                            trailing: Text(
                              item.payment.paymentType.label,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'سجل الحضور (${p.attendanceHistory.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (p.attendanceHistory.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'لا توجد سجلات حضور بعد',
                        ),
                      ),
                    )
                  else
                    ...p.attendanceHistory.take(40).map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Card(
                              child: ListTile(
                                dense: true,
                                title: Text(
                                  '${item.groupName} • ${item.sessionDate}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(item.sessionTime),
                                trailing: _StatusBadge(status: item.status),
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final AttendanceStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      AttendanceStatus.present => (AppColors.successLight, AppColors.success),
      AttendanceStatus.absent => (AppColors.dangerLight, AppColors.danger),
      AttendanceStatus.excused => (AppColors.infoLight, AppColors.info),
      AttendanceStatus.late => (AppColors.amberLight, AppColors.amber),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
