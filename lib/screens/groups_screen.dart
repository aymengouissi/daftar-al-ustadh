import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'students_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

enum _GroupFilter { all, monthly, perSession, highSchool, middleSchool }

class _GroupsScreenState extends State<GroupsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showSearch = false;
  bool _loading = true;
  _GroupFilter _filter = _GroupFilter.all;
  List<GroupSummary> _allGroups = [];

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadGroups() async {
    setState(() => _loading = true);
    final items = await AppRepository.instance.getGroupSummaries();
    if (!mounted) return;
    setState(() {
      _allGroups = items;
      _loading = false;
    });
  }

  List<GroupSummary> get _filteredGroups {
    final query = _searchController.text.trim().toLowerCase();
    return _allGroups.where((item) {
      final matchesFilter = switch (_filter) {
        _GroupFilter.all => true,
        _GroupFilter.monthly =>
          item.group.defaultPaymentMode == PaymentMode.monthly,
        _GroupFilter.perSession =>
          item.group.defaultPaymentMode == PaymentMode.perSession,
        _GroupFilter.highSchool => item.group.level.contains('ثانوي'),
        _GroupFilter.middleSchool => item.group.level.contains('متوسط'),
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return item.group.name.toLowerCase().contains(query) ||
          item.group.subject.toLowerCase().contains(query) ||
          item.group.level.toLowerCase().contains(query);
    }).toList();
  }

  int _countFor(_GroupFilter f) => _allGroups.where((item) {
        return switch (f) {
          _GroupFilter.all => true,
          _GroupFilter.monthly =>
            item.group.defaultPaymentMode == PaymentMode.monthly,
          _GroupFilter.perSession =>
            item.group.defaultPaymentMode == PaymentMode.perSession,
          _GroupFilter.highSchool => item.group.level.contains('ثانوي'),
          _GroupFilter.middleSchool => item.group.level.contains('متوسط'),
        };
      }).length;

  Future<void> _openGroupForm({GroupModel? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _GroupFormSheet(existing: existing),
    );
    if (saved == true) {
      await _loadGroups();
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalStudents =
        _allGroups.fold<int>(0, (sum, item) => sum + item.studentCount);
    final groups = _filteredGroups;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadGroups,
          color: AppColors.primary,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                                  'الأفواج',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_allGroups.length} أفواج نشطة • $totalStudents تلميذاً مسجلاً',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _SquareIconButton(
                            icon: _showSearch ? Icons.close : Icons.search,
                            onTap: () {
                              setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchController.clear();
                                }
                              });
                            },
                          ),
                        ],
                      ),
                      if (_showSearch) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'ابحث باسم الفوج أو المادة أو المستوى...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChipPill(
                              label: 'الكل (${_countFor(_GroupFilter.all)})',
                              selected: _filter == _GroupFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _GroupFilter.all),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipPill(
                              label:
                                  'دفع شهري (${_countFor(_GroupFilter.monthly)})',
                              selected: _filter == _GroupFilter.monthly,
                              onTap: () => setState(
                                () => _filter = _GroupFilter.monthly,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipPill(
                              label:
                                  'بالحصة (${_countFor(_GroupFilter.perSession)})',
                              selected: _filter == _GroupFilter.perSession,
                              onTap: () => setState(
                                () => _filter = _GroupFilter.perSession,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterChipPill(
                              label:
                                  'ثانوي (${_countFor(_GroupFilter.highSchool)})',
                              selected: _filter == _GroupFilter.highSchool,
                              onTap: () => setState(
                                () => _filter = _GroupFilter.highSchool,
                              ),
                            ),
                            if (_countFor(_GroupFilter.middleSchool) > 0) ...[
                              const SizedBox(width: 8),
                              _FilterChipPill(
                                label:
                                    'متوسط (${_countFor(_GroupFilter.middleSchool)})',
                                selected: _filter == _GroupFilter.middleSchool,
                                onTap: () => setState(
                                  () => _filter = _GroupFilter.middleSchool,
                                ),
                              ),
                            ],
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
              else if (groups.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyGroupsView(
                    hasAnyGroups: _allGroups.isNotEmpty,
                    onAddGroup: () => _openGroupForm(),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  sliver: SliverList.separated(
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final summary = groups[index];
                      return _GroupCard(
                        summary: summary,
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  StudentsScreen(group: summary.group),
                            ),
                          );
                          await _loadGroups();
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openGroupForm(),
        icon: const Icon(Icons.add),
        label: const Text(
          'فوج جديد',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

class _GroupCard extends StatelessWidget {
  final GroupSummary summary;
  final VoidCallback onTap;

  const _GroupCard({required this.summary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = summary.group;
    final isMonthly = g.defaultPaymentMode == PaymentMode.monthly;
    final priceSuffix = isMonthly
        ? (g.isSessionCycleBilling ? '${g.sessionsPerCycle} حصص' : 'شهر')
        : 'حصة';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      g.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(
                    label: g.defaultPaymentMode.label,
                    bgColor: isMonthly
                        ? AppColors.primaryLight
                        : AppColors.infoLight,
                    textColor:
                        isMonthly ? AppColors.primaryDark : AppColors.info,
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                g.scheduleText,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _StatusBadge(
                          label: '${summary.studentCount} تلميذاً',
                          bgColor: AppColors.neutralLight,
                          textColor: AppColors.textPrimary,
                        ),
                        _StatusBadge(
                          label: '${summary.paidCount} منتظم',
                          bgColor: AppColors.successLight,
                          textColor: AppColors.success,
                        ),
                        _StatusBadge(
                          label: '${summary.overdueCount} متأخر',
                          bgColor: AppColors.dangerLight,
                          textColor: AppColors.danger,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${AppFormatters.formatDzd(g.defaultPrice)}/$priceSuffix',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'المحصّل: ${AppFormatters.formatDzd(summary.collectedAmount)} من ${AppFormatters.formatDzd(summary.expectedAmount)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${summary.progressPercent}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: summary.progressRatio,
                  minHeight: 7,
                  backgroundColor: AppColors.neutralLight,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupFormSheet extends StatefulWidget {
  final GroupModel? existing;

  const _GroupFormSheet({this.existing});

  @override
  State<_GroupFormSheet> createState() => _GroupFormSheetState();
}

class _GroupFormSheetState extends State<_GroupFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _subjectController;
  late final TextEditingController _levelController;
  late final TextEditingController _scheduleController;
  late final TextEditingController _priceController;
  late final TextEditingController _sessionsPerCycleController;
  late PaymentMode _paymentMode;
  late bool _useSessionCycle;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _subjectController = TextEditingController(text: e?.subject ?? '');
    _levelController = TextEditingController(text: e?.level ?? '');
    _scheduleController = TextEditingController(text: e?.scheduleText ?? '');
    _priceController = TextEditingController(
      text: e != null ? e.defaultPrice.toString() : '',
    );
    _useSessionCycle =
        e?.sessionsPerCycle != null && e!.sessionsPerCycle! > 0;
    _sessionsPerCycleController = TextEditingController(
      text: _useSessionCycle ? e!.sessionsPerCycle.toString() : '8',
    );
    _paymentMode = e?.defaultPaymentMode ?? PaymentMode.monthly;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subjectController.dispose();
    _levelController.dispose();
    _scheduleController.dispose();
    _priceController.dispose();
    _sessionsPerCycleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final price = int.tryParse(_priceController.text.replaceAll(' ', '')) ?? 0;
    final int? sessionsPerCycle =
        (_paymentMode == PaymentMode.monthly && _useSessionCycle)
            ? int.tryParse(_sessionsPerCycleController.text.replaceAll(' ', ''))
            : null;
    final model = GroupModel(
      id: widget.existing?.id,
      name: _nameController.text.trim(),
      subject: _subjectController.text.trim(),
      level: _levelController.text.trim(),
      scheduleText: _scheduleController.text.trim(),
      defaultPaymentMode: _paymentMode,
      defaultPrice: price,
      sessionsPerCycle: sessionsPerCycle,
      isArchived: widget.existing?.isArchived ?? false,
    );
    await AppRepository.instance.saveGroup(model);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: SingleChildScrollView(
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
              Text(
                widget.existing == null ? 'إنشاء فوج جديد' : 'تعديل الفوج',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسم الفوج',
                  hintText: 'مثال: 3 ثانوي — رياضيات',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم الفوج' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _subjectController,
                      decoration: const InputDecoration(
                        labelText: 'المادة',
                        hintText: 'رياضيات',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _levelController,
                      decoration: const InputDecoration(
                        labelText: 'المستوى',
                        hintText: '3 ثانوي',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _scheduleController,
                decoration: const InputDecoration(
                  labelText: 'أيام ووقت الحصة',
                  hintText: 'مثال: الأحد، الثلاثاء • 17:00',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل التوقيت' : null,
              ),
              const SizedBox(height: 14),
              const Text(
                'نمط الدفع الافتراضي',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 8),
              SegmentedButton<PaymentMode>(
                segments: const [
                  ButtonSegment(
                    value: PaymentMode.monthly,
                    label: Text('دفع شهري'),
                    icon: Icon(Icons.calendar_month),
                  ),
                  ButtonSegment(
                    value: PaymentMode.perSession,
                    label: Text('بالحصة'),
                    icon: Icon(Icons.payments_outlined),
                  ),
                ],
                selected: {_paymentMode},
                onSelectionChanged: (set) =>
                    setState(() => _paymentMode = set.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _paymentMode == PaymentMode.monthly
                      ? 'السعر الشهري (د.ج)'
                      : 'سعر الحصة الواحدة (د.ج)',
                  hintText: _paymentMode == PaymentMode.monthly ? '3000' : '600',
                  suffixText: 'د.ج',
                ),
                validator: (v) {
                  final parsed = int.tryParse((v ?? '').replaceAll(' ', ''));
                  if (parsed == null || parsed <= 0) {
                    return 'أدخل مبلغاً صحيحاً';
                  }
                  return null;
                },
              ),
              if (_paymentMode == PaymentMode.monthly) ...[
                const SizedBox(height: 14),
                const Text(
                  'طريقة احتساب الشهر',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('حسب الشهر'),
                      icon: Icon(Icons.date_range_outlined),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('بعدد الحصص'),
                      icon: Icon(Icons.repeat_outlined),
                    ),
                  ],
                  selected: {_useSessionCycle},
                  onSelectionChanged: (set) =>
                      setState(() => _useSessionCycle = set.first),
                ),
                if (_useSessionCycle) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _sessionsPerCycleController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'عدد الحصص لإكمال الشهر',
                      hintText: 'مثال: 8',
                      suffixText: 'حصص',
                      helperText:
                          'بعد إكمال هذا العدد من الحصص يُستحق دفع الشهر التالي تلقائياً.',
                    ),
                    validator: (v) {
                      if (!_useSessionCycle) return null;
                      final parsed =
                          int.tryParse((v ?? '').replaceAll(' ', ''));
                      if (parsed == null || parsed <= 0 || parsed > 100) {
                        return 'أدخل عدداً صحيحاً بين 1 و 100';
                      }
                      return null;
                    },
                  ),
                ],
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'جاري الحفظ...'
                      : widget.existing == null
                          ? 'إضافة الفوج'
                          : 'حفظ التعديلات',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyGroupsView extends StatelessWidget {
  final bool hasAnyGroups;
  final VoidCallback onAddGroup;

  const _EmptyGroupsView({
    required this.hasAnyGroups,
    required this.onAddGroup,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.groups_outlined,
                size: 40,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasAnyGroups
                  ? 'لا توجد أفواج مطابقة للبحث'
                  : 'لم تُضف أي فوج بعد',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyGroups
                  ? 'جرّب تغيير الفلتر أو عبارة البحث.'
                  : 'ابدأ بإنشاء أول فوج لإضافة التلاميذ ومتابعة الحضور والمدفوعات.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (!hasAnyGroups) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: onAddGroup,
                icon: const Icon(Icons.add),
                label: const Text('إنشاء أول فوج'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _SquareIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, color: AppColors.textPrimary, size: 22),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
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

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _StatusBadge({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}
