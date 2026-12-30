import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Right-side RTL persistent navigation sidebar used on wide desktop screens.
class DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final int overdueCount;
  final bool extended;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenExpenses;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenSettings;

  const DesktopSidebar({
    super.key,
    required this.selectedIndex,
    required this.overdueCount,
    required this.extended,
    required this.onSelectTab,
    required this.onOpenSchedule,
    required this.onOpenExpenses,
    required this.onOpenReports,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final destinations = [
      (
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: S.navHome,
        badge: 0,
      ),
      (
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups,
        label: S.navGroups,
        badge: 0,
      ),
      (
        icon: Icons.event_available_outlined,
        selectedIcon: Icons.event_available,
        label: S.navAttendance,
        badge: 0,
      ),
      (
        icon: Icons.error_outline,
        selectedIcon: Icons.error,
        label: S.navOverdue,
        badge: overdueCount,
      ),
      (
        icon: Icons.bar_chart_outlined,
        selectedIcon: Icons.bar_chart,
        label: S.navIncome,
        badge: 0,
      ),
    ];

    final shortcuts = [
      (
        icon: Icons.calendar_month_outlined,
        label: S.schedule,
        onTap: onOpenSchedule,
      ),
      (
        icon: Icons.receipt_long_outlined,
        label: S.expenses,
        onTap: onOpenExpenses,
      ),
      (
        icon: Icons.description_outlined,
        label: S.reportsTitle,
        onTap: onOpenReports,
      ),
      (
        icon: Icons.settings_outlined,
        label: S.settingsTitle,
        onTap: onOpenSettings,
      ),
    ];

    return Container(
      width: extended ? 252 : 84,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: BorderDirectional(
          end: BorderSide(color: AppColors.border),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment:
              extended ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
          children: [
            // Brand header
            Padding(
              padding: EdgeInsets.fromLTRB(
                extended ? 18 : 12,
                20,
                extended ? 18 : 12,
                14,
              ),
              child: extended
                  ? Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            'assets/images/app_logo.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                S.appTitle,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'نسخة الكمبيوتر • ${S.offlineBadge}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Tooltip(
                      message: S.appTitle,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/app_logo.png',
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
            ),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),

            // Main destinations
            Padding(
              padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 8),
              child: Column(
                crossAxisAlignment: extended
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.center,
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _NavItemTile(
                        icon: destinations[i].icon,
                        selectedIcon: destinations[i].selectedIcon,
                        label: destinations[i].label,
                        badge: destinations[i].badge,
                        selected: selectedIndex == i,
                        extended: extended,
                        shortcutHint: extended ? 'Ctrl+${i + 1}' : null,
                        onTap: () => onSelectTab(i),
                      ),
                    ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Divider(height: 1, color: AppColors.border),
            ),

            if (extended)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text(
                  'أدوات سريعة',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),

            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 8),
                child: Column(
                  crossAxisAlignment: extended
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    for (final item in shortcuts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: _ShortcutTile(
                          icon: item.icon,
                          label: item.label,
                          extended: extended,
                          onTap: item.onTap,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (extended)
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.18),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.offline_pin_outlined,
                      size: 16,
                      color: AppColors.primaryDark,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'بياناتك محفوظة محلياً على جهازك',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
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

class _NavItemTile extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;
  final bool selected;
  final bool extended;
  final String? shortcutHint;
  final VoidCallback onTap;

  const _NavItemTile({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.badge,
    required this.selected,
    required this.extended,
    required this.shortcutHint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = selected ? AppColors.primaryLight : Colors.transparent;
    final fgColor = selected ? AppColors.primaryDark : AppColors.textSecondary;

    final iconWidget = Badge(
      isLabelVisible: badge > 0,
      label: Text('$badge'),
      backgroundColor: AppColors.danger,
      child: Icon(selected ? selectedIcon : icon, color: fgColor, size: 22),
    );

    if (!extended) {
      return Tooltip(
        message: label,
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconWidget,
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: fgColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(selected ? selectedIcon : icon, color: fgColor, size: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? AppColors.primaryDark
                        : AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                )
              else if (shortcutHint != null)
                Text(
                  shortcutHint!,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary.withValues(alpha: 0.65),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool extended;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.extended,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (!extended) {
      return Tooltip(
        message: label,
        child: IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: AppColors.textSecondary, size: 21),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              Icon(icon, color: AppColors.textSecondary, size: 19),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.chevron_left,
                size: 16,
                color: AppColors.textSecondary.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
