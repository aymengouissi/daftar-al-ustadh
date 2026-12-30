import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../services/app_state.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'expenses_screen.dart';
import 'reports_screen.dart';
import 'schedule_screen.dart';
import 'settings_screen.dart';
import 'students_screen.dart';

class HomeScreen extends StatefulWidget {
  final void Function(int tabIndex, {GroupModel? group}) onNavigateTab;
  final VoidCallback? onDataChanged;

  const HomeScreen({
    super.key,
    required this.onNavigateTab,
    this.onDataChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  String _teacherName = '';
  String _lastBackupAt = '';
  List<GroupSummary> _groups = [];
  Map<int, Map<String, int>> _todayAttendance = {};
  int _overdueCount = 0;
  DashboardKpis _kpis = const DashboardKpis(
    totalActiveStudents: 0,
    totalActiveGroups: 0,
    todaySessionsCount: 0,
    todayPresentCount: 0,
    todayAbsentCount: 0,
    monthCollected: 0,
    monthDebts: 0,
    monthExpenses: 0,
  );

  String get _todayIso => AppFormatters.toIsoDate();

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);
    final teacherName =
        await AppRepository.instance.getSetting('teacher_name');
    final lastBackup =
        await AppRepository.instance.getSetting('last_backup_at');
    final groups = await AppRepository.instance.getGroupSummaries();
    final overdue = await AppRepository.instance.getOverdueItems();
    final kpis = await AppRepository.instance.getDashboardKpis();

    final Map<int, Map<String, int>> att = {};
    for (final g in groups) {
      if (g.group.id != null) {
        att[g.group.id!] = await AppRepository.instance
            .getSessionAttendanceCounts(g.group.id!, _todayIso);
      }
    }

    if (!mounted) return;
    setState(() {
      _teacherName = teacherName;
      _lastBackupAt = lastBackup;
      _groups = groups;
      _todayAttendance = att;
      _overdueCount = overdue.length;
      _kpis = kpis;
      _loading = false;
    });
  }

  String _backupBannerText() {
    if (_lastBackupAt.isEmpty) {
      return 'لم يتم إنشاء نسخة احتياطية بعد';
    }
    final parsed = DateTime.tryParse(_lastBackupAt);
    if (parsed == null) return 'آخر نسخة احتياطية محفوظة محلياً';
    final days = DateTime.now().difference(parsed).inDays;
    if (days <= 0) return 'آخر نسخة احتياطية: اليوم';
    return 'آخر نسخة احتياطية: منذ $days يوم';
  }

  String _todayArabicHeader() {
    const weekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final now = DateTime.now();
    final wd = weekdays[now.weekday - 1];
    final m = AppFormatters.arabicMonths[now.month - 1];
    return '$wd ${now.day} $m ${now.year}';
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    await _loadDashboard();
    widget.onDataChanged?.call();
  }

  Future<void> _seedDemo() async {
    final loaded = await AppRepository.instance.loadDemoData();
    if (!loaded) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لا يمكن تحميل البيانات التجريبية: التطبيق يحتوي بيانات')),
      );
      return;
    }
    await AppStateController.instance.refreshDemoMode();
    await _loadDashboard();
    widget.onDataChanged?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحميل البيانات التجريبية بنجاح')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalStudents =
        _groups.fold<int>(0, (sum, g) => sum + g.studentCount);
    final totalCollected =
        _groups.fold<int>(0, (sum, g) => sum + g.collectedAmount);
    final totalExpected =
        _groups.fold<int>(0, (sum, g) => sum + g.expectedAmount);
    final totalRemaining =
        (totalExpected - totalCollected).clamp(0, 1 << 30);
    final percent = totalExpected <= 0
        ? 0
        : ((totalCollected / totalExpected) * 100).round().clamp(0, 100);
    final currentMonth =
        AppFormatters.formatMonthKey(AppFormatters.currentMonthKey());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
        color: AppColors.primary,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  Container(
                    height: 155,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(24),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'دفتر الأستاذ',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.wifi_off,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'دون إنترنت',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _teacherName.isNotEmpty
                                    ? '$_teacherName • ${_todayArabicHeader()}'
                                    : _todayArabicHeader(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: _openSettings,
                            borderRadius: BorderRadius.circular(12),
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.settings_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 118, 16, 0),
                    child: Card(
                      elevation: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'مداخيل شهر $currentMonth',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.successLight,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'تحصيل $percent%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppFormatters.formatDzd(totalCollected),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: totalExpected <= 0
                                    ? 0
                                    : (totalCollected / totalExpected)
                                        .clamp(0.0, 1.0),
                                minHeight: 8,
                                backgroundColor: AppColors.neutralLight,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'المتبقي: ${AppFormatters.formatDzd(totalRemaining)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                ),
                                Text(
                                  'المتوقع: ${AppFormatters.formatDzd(totalExpected)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      Expanded(
                        child: _KpiTile(
                          icon: Icons.groups_outlined,
                          iconBg: AppColors.primaryLight,
                          iconColor: AppColors.primaryDark,
                          title: '$totalStudents تلميذ',
                          subtitle: '${_groups.length} أفواج نشطة',
                          onTap: () => widget.onNavigateTab(1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiTile(
                          icon: Icons.error_outline,
                          iconBg: AppColors.dangerLight,
                          iconColor: AppColors.danger,
                          title: '$_overdueCount متأخر',
                          subtitle: 'أرسل تذكيراً',
                          borderColor: AppColors.danger.withValues(alpha: 0.25),
                          titleColor: AppColors.danger,
                          onTap: () => widget.onNavigateTab(3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _KpiTile(
                          icon: Icons.calendar_today_outlined,
                          iconBg: AppColors.infoLight,
                          iconColor: AppColors.info,
                          title: '${_kpis.todaySessionsCount} حصص اليوم',
                          subtitle:
                              '${_kpis.todayPresentCount} حاضر • ${_kpis.todayAbsentCount} غائب',
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ScheduleScreen(),
                              ),
                            );
                            await _loadDashboard();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _KpiTile(
                          icon: Icons.account_balance_outlined,
                          iconBg: AppColors.successLight,
                          iconColor: AppColors.success,
                          title: AppFormatters.formatDzd(_kpis.monthNetProfit),
                          subtitle:
                              'مصروف: ${AppFormatters.formatDzd(_kpis.monthExpenses)}',
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ExpensesScreen(),
                              ),
                            );
                            await _loadDashboard();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _openSettings,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.amberLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.amber.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppColors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _backupBannerText(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.amber,
                              ),
                            ),
                          ),
                          const Text(
                            'حفظ الآن',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.amber,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'إجراءات سريعة',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _QuickActionButton(
                        icon: Icons.event_available_outlined,
                        label: 'تسجيل حضور',
                        bg: AppColors.primaryLight,
                        fg: AppColors.primaryDark,
                        onTap: () => widget.onNavigateTab(2),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'تسجيل دفعة',
                        bg: AppColors.successLight,
                        fg: AppColors.success,
                        onTap: () => widget.onNavigateTab(3),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.person_add_alt_1_outlined,
                        label: 'إضافة تلميذ',
                        bg: AppColors.infoLight,
                        fg: AppColors.info,
                        onTap: () => widget.onNavigateTab(1),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.calendar_month_outlined,
                        label: 'إضافة حصة',
                        bg: AppColors.amberLight,
                        fg: AppColors.amber,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ScheduleScreen(),
                            ),
                          );
                          await _loadDashboard();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _QuickActionButton(
                        icon: Icons.group_add_outlined,
                        label: 'إنشاء فوج',
                        bg: AppColors.primaryLight,
                        fg: AppColors.primaryDark,
                        onTap: () => widget.onNavigateTab(1),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.trending_down_outlined,
                        label: 'المصاريف',
                        bg: AppColors.dangerLight,
                        fg: AppColors.danger,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ExpensesScreen(),
                            ),
                          );
                          await _loadDashboard();
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.picture_as_pdf_outlined,
                        label: 'التقارير',
                        bg: AppColors.infoLight,
                        fg: AppColors.info,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ReportsScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionButton(
                        icon: Icons.chat_bubble_outline,
                        label: 'تذكير ولي',
                        bg: AppColors.amberLight,
                        fg: AppColors.amber,
                        onTap: () => widget.onNavigateTab(3),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'الأفواج وحصص اليوم',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigateTab(1),
                        child: const Text('كل الأفواج'),
                      ),
                    ],
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_groups.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Text(
                              'التطبيق فارغ وجاهز لبياناتك',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'يمكنك إنشاء أول فوج من تبويب الأفواج، أو تحميل بيانات تجريبية لتجربة كل الشاشات فوراً.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () => widget.onNavigateTab(1),
                                    child: const Text('إنشاء أول فوج'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: _seedDemo,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: const Text('بيانات تجريبية'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._groups.map((summary) {
                      final g = summary.group;
                      final att = _todayAttendance[g.id] ??
                          const {'recorded': 0, 'present': 0, 'absent': 0};
                      final isRecorded = (att['recorded'] ?? 0) == 1;
                      final isMonthly =
                          g.defaultPaymentMode == PaymentMode.monthly;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        g.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isMonthly
                                            ? AppColors.primaryLight
                                            : AppColors.infoLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        g.defaultPaymentMode.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isMonthly
                                              ? AppColors.primaryDark
                                              : AppColors.info,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (isRecorded)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.successLight,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'تم التسجيل ✓',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.success,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${g.scheduleText} • ${summary.studentCount} تلميذاً',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (isRecorded)
                                  Row(
                                    children: [
                                      Text(
                                        'الحضور: ${att['present']} حاضر',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.success,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${att['absent']} غائب',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: () =>
                                            widget.onNavigateTab(2, group: g),
                                        child: const Text('تعديل'),
                                      ),
                                    ],
                                  )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () =>
                                              widget.onNavigateTab(2, group: g),
                                          icon: const Icon(
                                            Icons.event_available,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'بدء تسجيل الحضور والدفع',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.outlined(
                                        tooltip: 'عرض التلاميذ',
                                        onPressed: () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  StudentsScreen(group: g),
                                            ),
                                          );
                                          await _loadDashboard();
                                        },
                                        icon: const Icon(Icons.people_outline),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Color? borderColor;
  final Color? titleColor;
  final VoidCallback onTap;

  const _KpiTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.borderColor,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor ?? AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: titleColor ?? AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: fg, size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
