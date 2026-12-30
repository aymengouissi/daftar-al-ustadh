import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_repository.dart';
import 'l10n/app_strings.dart';
import 'models/models.dart';
import 'screens/attendance_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/groups_screen.dart';
import 'screens/home_screen.dart';
import 'screens/income_screen.dart';
import 'screens/overdue_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/privacy_policy_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/settings_screen.dart';
import 'services/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/desktop_sidebar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStateController.instance.loadFromDatabase();
  runApp(const DaftarAlUstadhApp());
}

class DaftarAlUstadhApp extends StatefulWidget {
  const DaftarAlUstadhApp({super.key});

  @override
  State<DaftarAlUstadhApp> createState() => _DaftarAlUstadhAppState();
}

class _DaftarAlUstadhAppState extends State<DaftarAlUstadhApp>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    final appState = AppStateController.instance;
    if (lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
    } else if (lifecycleState == AppLifecycleState.resumed) {
      final leftAt = _backgroundedAt;
      _backgroundedAt = null;
      if (leftAt != null && appState.hasPin) {
        final elapsed = DateTime.now().difference(leftAt).inSeconds;
        if (elapsed >= appState.lockTimeoutSeconds) {
          appState.lockIfProtected();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateController.instance;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'Daftar Al Ustadh – دفتر الأستاذ',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: state.locale,
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) {
            final content = child ?? const SizedBox.shrink();
            if (!state.isLocked) return content;
            return Stack(
              children: [
                Offstage(
                  offstage: true,
                  child: ExcludeFocus(child: content),
                ),
                Positioned.fill(
                  child: ScaffoldMessenger(
                    child: HeroControllerScope.none(
                      child: Navigator(
                        key: const ValueKey('pin_lock_navigator'),
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (_) => PinLockScreen(onUnlocked: () {}),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          home: !state.privacyAccepted
              ? const PrivacyPolicyScreen(requireAcceptance: true)
              : const MainShellScreen(),
        );
      },
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;
  int _refreshToken = 0;
  int _overdueCount = 0;
  int _seenDataVersion = 0;
  GroupModel? _attendanceInitialGroup;

  @override
  void initState() {
    super.initState();
    _seenDataVersion = AppStateController.instance.dataVersion;
    AppStateController.instance.addListener(_onAppState);
    _refreshBadge();
  }

  @override
  void dispose() {
    AppStateController.instance.removeListener(_onAppState);
    super.dispose();
  }

  void _onAppState() {
    final version = AppStateController.instance.dataVersion;
    if (version != _seenDataVersion) {
      _seenDataVersion = version;
      _attendanceInitialGroup = null;
      _navigateToTab(0);
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _exitDemo() async {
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
  }

  Future<void> _refreshBadge() async {
    final overdue = await AppRepository.instance.getOverdueItems();
    if (!mounted) return;
    setState(() => _overdueCount = AppRepository.countUniqueOverdueStudents(overdue));
  }

  void _navigateToTab(int index, {GroupModel? group}) {
    setState(() {
      _selectedIndex = index;
      if (index == 2) {
        _attendanceInitialGroup = group;
      }
      _refreshToken++;
    });
    _refreshBadge();
  }

  Future<void> _openPage(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (!mounted) return;
    setState(() => _refreshToken++);
    await _refreshBadge();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 900;
    final isExtended = screenWidth >= 1100;

    final Widget body = switch (_selectedIndex) {
      0 => HomeScreen(
          key: ValueKey('home_$_refreshToken'),
          onNavigateTab: _navigateToTab,
          onDataChanged: _refreshBadge,
        ),
      1 => GroupsScreen(key: ValueKey('groups_$_refreshToken')),
      2 => AttendanceScreen(
          key: ValueKey('att_${_attendanceInitialGroup?.id}_$_refreshToken'),
          initialGroup: _attendanceInitialGroup,
        ),
      3 => OverdueScreen(
          key: ValueKey('overdue_$_refreshToken'),
          onDataChanged: _refreshBadge,
        ),
      _ => IncomeScreen(key: ValueKey('income_$_refreshToken')),
    };

    final mainContent = Column(
      children: [
        if (_selectedIndex == 0 && AppStateController.instance.demoMode)
          SafeArea(
            bottom: false,
            child: MaterialBanner(
              content: const Text('أنت في الوضع التجريبي'),
              actions: [
                TextButton(
                  onPressed: _exitDemo,
                  child: const Text('الخروج من الوضع التجريبي'),
                ),
              ],
            ),
          ),
        Expanded(
          child: Container(
            color: AppColors.background,
            alignment: isWide ? Alignment.topCenter : Alignment.center,
            child: isWide
                ? ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: body,
                    ),
                  )
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: body,
                  ),
          ),
        ),
      ],
    );

    final scaffold = Scaffold(
      body: isWide
          ? Row(
              children: [
                DesktopSidebar(
                  selectedIndex: _selectedIndex,
                  overdueCount: _overdueCount,
                  extended: isExtended,
                  onSelectTab: (index) => _navigateToTab(index),
                  onOpenSchedule: () => _openPage(const ScheduleScreen()),
                  onOpenExpenses: () => _openPage(const ExpensesScreen()),
                  onOpenReports: () => _openPage(const ReportsScreen()),
                  onOpenSettings: () => _openPage(const SettingsScreen()),
                ),
                Expanded(child: mainContent),
              ],
            )
          : mainContent,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) => _navigateToTab(index),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: S.navHome,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.groups_outlined),
                  selectedIcon: const Icon(Icons.groups),
                  label: S.navGroups,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.event_available_outlined),
                  selectedIcon: const Icon(Icons.event_available),
                  label: S.navAttendance,
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _overdueCount > 0,
                    label: Text('$_overdueCount'),
                    backgroundColor: AppColors.danger,
                    child: const Icon(Icons.error_outline),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: _overdueCount > 0,
                    label: Text('$_overdueCount'),
                    backgroundColor: AppColors.danger,
                    child: const Icon(Icons.error),
                  ),
                  label: S.navOverdue,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.bar_chart_outlined),
                  selectedIcon: const Icon(Icons.bar_chart),
                  label: S.navIncome,
                ),
              ],
            ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _navigateToTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _navigateToTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _navigateToTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            _navigateToTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
            _navigateToTab(4),
      },
      child: Focus(
        autofocus: true,
        child: scaffold,
      ),
    );
  }
}
