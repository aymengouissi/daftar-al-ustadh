import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'message_sheet.dart';
import 'payment_sheet.dart';

class OverdueScreen extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const OverdueScreen({super.key, this.onDataChanged});

  @override
  State<OverdueScreen> createState() => _OverdueScreenState();
}

enum _OverdueFilter { all, monthly, perSession, partial }

class _OverdueScreenState extends State<OverdueScreen> {
  bool _loading = true;
  _OverdueFilter _filter = _OverdueFilter.all;
  List<OverdueItemView> _items = [];

  @override
  void initState() {
    super.initState();
    _loadOverdue();
  }

  Future<void> _loadOverdue() async {
    setState(() => _loading = true);
    final items = await AppRepository.instance.getOverdueItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  List<OverdueItemView> get _filtered => _items.where((item) {
        return switch (_filter) {
          _OverdueFilter.all => true,
          _OverdueFilter.monthly => item.isMonthly && !item.isPartial,
          _OverdueFilter.perSession => !item.isMonthly,
          _OverdueFilter.partial => item.isPartial,
        };
      }).toList();

  int _countFor(_OverdueFilter f) => _items.where((item) {
        return switch (f) {
          _OverdueFilter.all => true,
          _OverdueFilter.monthly => item.isMonthly && !item.isPartial,
          _OverdueFilter.perSession => !item.isMonthly,
          _OverdueFilter.partial => item.isPartial,
        };
      }).length;

  @override
  Widget build(BuildContext context) {
    final totalRemaining =
        _items.fold<int>(0, (sum, i) => sum + i.remainingAmount);
    final uniqueGroups = _items.map((i) => i.group.id).toSet().length;
    final filtered = _filtered;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadOverdue,
          color: AppColors.primary,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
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
                                  'المتأخرون عن الدفع',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_items.length} تلميذاً عبر $uniqueGroups أفواج • ${AppFormatters.formatMonthKey(AppFormatters.currentMonthKey())}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.dangerLight,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              AppFormatters.formatDzd(totalRemaining),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _OverdueFilterPill(
                              label: 'الكل (${_countFor(_OverdueFilter.all)})',
                              selected: _filter == _OverdueFilter.all,
                              activeColor: AppColors.danger,
                              onTap: () =>
                                  setState(() => _filter = _OverdueFilter.all),
                            ),
                            const SizedBox(width: 8),
                            _OverdueFilterPill(
                              label:
                                  'شهري (${_countFor(_OverdueFilter.monthly)})',
                              selected: _filter == _OverdueFilter.monthly,
                              activeColor: AppColors.primary,
                              onTap: () => setState(
                                () => _filter = _OverdueFilter.monthly,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _OverdueFilterPill(
                              label:
                                  'بالحصة (${_countFor(_OverdueFilter.perSession)})',
                              selected: _filter == _OverdueFilter.perSession,
                              activeColor: AppColors.info,
                              onTap: () => setState(
                                () => _filter = _OverdueFilter.perSession,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _OverdueFilterPill(
                              label:
                                  'دفعة جزئية (${_countFor(_OverdueFilter.partial)})',
                              selected: _filter == _OverdueFilter.partial,
                              activeColor: AppColors.amber,
                              onTap: () => setState(
                                () => _filter = _OverdueFilter.partial,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_loading)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filtered.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 48,
                            color: AppColors.success,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'لا يوجد متأخرون في هذه الفئة',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _OverdueCard(
                        item: item,
                        onWhatsApp: () => showReadyMessageSheet(
                          context,
                          group: item.group,
                          studentView: item.studentView,
                          monthKey: item.monthKey,
                          initialTemplateKey: item.isMonthly
                              ? 'monthly_reminder'
                              : 'sessions_reminder',
                        ),
                        onSms: () => showReadyMessageSheet(
                          context,
                          group: item.group,
                          studentView: item.studentView,
                          monthKey: item.monthKey,
                          initialTemplateKey: item.isMonthly
                              ? 'monthly_reminder'
                              : 'sessions_reminder',
                        ),
                        onPay: () async {
                          final saved = await showRecordPaymentSheet(
                            context,
                            group: item.group,
                            studentView: item.studentView,
                            monthKey: item.monthKey,
                          );
                          if (saved == true) {
                            await _loadOverdue();
                            widget.onDataChanged?.call();
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverdueCard extends StatelessWidget {
  final OverdueItemView item;
  final VoidCallback onWhatsApp;
  final VoidCallback onSms;
  final VoidCallback onPay;

  const _OverdueCard({
    required this.item,
    required this.onWhatsApp,
    required this.onSms,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final sv = item.studentView;
    final badgeLabel = item.isPartial
        ? 'جزئي'
        : item.isMonthly
            ? 'شهري'
            : 'بالحصة';
    final badgeBg = item.isPartial
        ? AppColors.amberLight
        : item.isMonthly
            ? AppColors.primaryLight
            : AppColors.infoLight;
    final badgeFg = item.isPartial
        ? AppColors.amber
        : item.isMonthly
            ? AppColors.primaryDark
            : AppColors.info;

    final monthLabel = AppFormatters.formatMonthKey(item.monthKey);
    final reasonText = item.isPartial
        ? 'متبقي دفعة جزئية — $monthLabel (مدفوع ${AppFormatters.formatDzd(sv.paidThisMonth)})'
        : item.isMonthly
            ? 'شهر $monthLabel غير مسدّد'
            : '${sv.unpaidSessionsCount} حصص غير مدفوعة — $monthLabel';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              sv.student.fullName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              badgeLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.group.name,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reasonText,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  AppFormatters.formatDzd(item.remainingAmount),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SmallActionButton(
                    label: 'واتساب',
                    icon: Icons.chat,
                    bg: AppColors.whatsapp,
                    fg: Colors.white,
                    onTap: onWhatsApp,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmallActionButton(
                    label: 'SMS',
                    icon: Icons.sms_outlined,
                    bg: AppColors.info,
                    fg: Colors.white,
                    onTap: onSms,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SmallActionButton(
                    label: 'تسجيل دفع',
                    icon: Icons.check,
                    bg: AppColors.primaryLight,
                    fg: AppColors.primaryDark,
                    onTap: onPay,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _SmallActionButton({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverdueFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _OverdueFilterPill({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? activeColor : AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? activeColor : AppColors.border,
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
