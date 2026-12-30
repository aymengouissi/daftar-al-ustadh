import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/contact_launcher.dart';
import '../data/app_repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'student_profile_screen.dart';

class StudentsScreen extends StatefulWidget {
  final GroupModel group;

  const StudentsScreen({super.key, required this.group});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

enum _StudentFilter { all, paid, overdue }

class _StudentsScreenState extends State<StudentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  late GroupModel _group;
  bool _loading = true;
  _StudentFilter _filter = _StudentFilter.all;
  List<EnrolledStudentView> _students = [];

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    _loadStudents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStudents() async {
    setState(() => _loading = true);
    final list = await AppRepository.instance.getStudentsForGroup(_group);
    if (!mounted) return;
    setState(() {
      _students = list;
      _loading = false;
    });
  }

  List<EnrolledStudentView> get _filteredStudents {
    final query = _searchController.text.trim().toLowerCase();
    return _students.where((item) {
      final matchesFilter = switch (_filter) {
        _StudentFilter.all => true,
        _StudentFilter.paid => !item.isOverdue,
        _StudentFilter.overdue => item.isOverdue,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return item.student.fullName.toLowerCase().contains(query) ||
          item.student.parentName.toLowerCase().contains(query) ||
          item.student.parentPhone.replaceAll(' ', '').contains(query);
    }).toList();
  }

  int get _paidCount => _students.where((s) => !s.isOverdue).length;
  int get _overdueCount => _students.where((s) => s.isOverdue).length;

  Future<void> _openStudentForm({EnrolledStudentView? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _StudentFormSheet(
        group: _group,
        existing: existing,
      ),
    );
    if (saved == true) {
      await _loadStudents();
    }
  }

  Future<void> _openEditGroup() async {
    final updated = await showModalBottomSheet<GroupModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditGroupQuickSheet(group: _group),
    );
    if (updated != null) {
      setState(() => _group = updated);
      await _loadStudents();
    }
  }

  Future<void> _launchWhatsApp(EnrolledStudentView item) async {
    final month = AppFormatters.formatMonthKey(AppFormatters.currentMonthKey());
    final message = item.isOverdue
        ? 'السلام عليكم ${item.student.parentName}، نذكّركم بمستحقات التلميذ(ة) ${item.student.fullName} في فوج ${_group.name} لشهر $month (${AppFormatters.formatDzd(item.remainingAmount)}). شكراً لتعاونكم.'
        : 'السلام عليكم ${item.student.parentName}، تحية طيبة بخصوص التلميذ(ة) ${item.student.fullName} في فوج ${_group.name}.';
    final uri =
        AppFormatters.buildWhatsAppUri(item.student.parentPhone, message);
    if (uri != null) {
      await launchContact(context, uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchCall(String phone) async {
    final normalized = AppFormatters.normalizeAlgerianPhone(phone) ?? phone;
    final uri = Uri(scheme: 'tel', path: normalized);
    await launchContact(context, uri);
  }

  Future<void> _confirmRemove(EnrolledStudentView item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إزالة التلميذ من الفوج؟'),
        content: Text(
          'سيتم إزالة ${item.student.fullName} من فوج ${_group.name}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('إزالة'),
          ),
        ],
      ),
    );
    if (confirmed == true && item.enrollment.id != null) {
      await AppRepository.instance.removeEnrollment(item.enrollment.id!);
      await _loadStudents();
    }
  }

  @override
  Widget build(BuildContext context) {
    final priceSuffix = _group.defaultPaymentMode == PaymentMode.monthly
        ? (_group.isSessionCycleBilling
            ? '${_group.sessionsPerCycle} حصص'
            : 'شهر')
        : 'حصة';
    final filtered = _filteredStudents;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      _SquareButton(
                        icon: Icons.arrow_back,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _group.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_students.length} تلميذاً • ${AppFormatters.formatDzd(_group.defaultPrice)}/$priceSuffix • ${_group.scheduleText}',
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
                      _SquareButton(
                        icon: Icons.edit_outlined,
                        onTap: _openEditGroup,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم التلميذ أو رقم هاتف الولي...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterPill(
                          label: 'الكل (${_students.length})',
                          selected: _filter == _StudentFilter.all,
                          onTap: () =>
                              setState(() => _filter = _StudentFilter.all),
                        ),
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: 'مدفوع ($_paidCount)',
                          selected: _filter == _StudentFilter.paid,
                          onTap: () =>
                              setState(() => _filter = _StudentFilter.paid),
                        ),
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: 'متأخرون ($_overdueCount)',
                          selected: _filter == _StudentFilter.overdue,
                          onTap: () =>
                              setState(() => _filter = _StudentFilter.overdue),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.person_search_outlined,
                                  size: 48,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _students.isEmpty
                                      ? 'لا يوجد تلاميذ في هذا الفوج بعد'
                                      : 'لا توجد نتائج مطابقة',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            return _StudentCard(
                              item: item,
                              avatarIndex: index,
                              onTap: () async {
                                if (item.student.id != null) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => StudentProfileScreen(
                                        studentId: item.student.id!,
                                      ),
                                    ),
                                  );
                                  await _loadStudents();
                                } else {
                                  await _openStudentForm(existing: item);
                                }
                              },
                              onLongPress: () => showModalBottomSheet<void>(
                                context: context,
                                builder: (ctx) => SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: const Icon(Icons.edit_outlined),
                                        title: const Text('تعديل بيانات التلميذ'),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          _openStudentForm(existing: item);
                                        },
                                      ),
                                      ListTile(
                                        leading: const Icon(
                                          Icons.person_remove_outlined,
                                          color: AppColors.danger,
                                        ),
                                        title: const Text(
                                          'إزالة من الفوج',
                                          style:
                                              TextStyle(color: AppColors.danger),
                                        ),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          _confirmRemove(item);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              onWhatsApp: () => _launchWhatsApp(item),
                              onCall: () => _launchCall(item.student.parentPhone),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openStudentForm(),
        icon: const Icon(Icons.add),
        label: const Text(
          'تلميذ جديد',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

class _StudentCard extends StatelessWidget {
  final EnrolledStudentView item;
  final int avatarIndex;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onWhatsApp;
  final VoidCallback onCall;

  const _StudentCard({
    required this.item,
    required this.avatarIndex,
    required this.onTap,
    required this.onLongPress,
    required this.onWhatsApp,
    required this.onCall,
  });

  static const List<(Color, Color)> _pastelPalette = [
    (Color(0xFFE6F4F2), Color(0xFF0F766E)),
    (Color(0xFFFEE2E2), Color(0xFFDC2626)),
    (Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    (Color(0xFFEDE9FE), Color(0xFF6D28D9)),
    (Color(0xFFFEF3C7), Color(0xFFB45309)),
  ];

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'ت';
    if (parts.length == 1) return parts.first.characters.first;
    return '${parts.first.characters.first}${parts.last.characters.first}';
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _pastelPalette[avatarIndex % _pastelPalette.length];
    final currentMonth =
        AppFormatters.arabicMonths[DateTime.now().month - 1];

    String badgeLabel;
    Color badgeBg;
    Color badgeFg;
    if (item.isExempt) {
      badgeLabel = 'معفى';
      badgeBg = AppColors.amberLight;
      badgeFg = AppColors.amber;
    } else if (item.isOverdue) {
      badgeLabel = 'متأخر';
      badgeBg = AppColors.dangerLight;
      badgeFg = AppColors.danger;
    } else if (item.hasCustomPrice) {
      badgeLabel = 'تخفيض إخوة';
      badgeBg = AppColors.infoLight;
      badgeFg = AppColors.info;
    } else {
      badgeLabel = 'مدفوع';
      badgeBg = AppColors.successLight;
      badgeFg = AppColors.success;
    }

    final paymentText = item.isExempt
        ? 'إعفاء كامل'
        : item.isSessionCycle
            ? item.isOverdue
                ? 'الشهر ${item.dueCycles} (${item.cycleCompletedSessions}/${item.cycleTargetSessions} حصة) • غير مدفوع ${AppFormatters.formatDzd(item.remainingAmount)}'
                : 'الحصص: ${item.cycleCompletedSessions}/${item.cycleTargetSessions} • ${AppFormatters.formatDzd(item.effectivePrice)}'
            : item.isOverdue
                ? '$currentMonth غير مدفوع • ${AppFormatters.formatDzd(item.remainingAmount)}'
                : '${item.effectiveMode.label} • ${AppFormatters.formatDzd(item.effectivePrice)}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials(item.student.fullName),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.student.fullName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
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
                    const SizedBox(height: 4),
                    Text(
                      'الولي: ${item.student.parentName} • ${AppFormatters.formatPhoneDisplay(item.student.parentPhone)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      paymentText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: item.isOverdue
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: item.isOverdue
                            ? AppColors.danger
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _ActionIconPill(
                icon: Icons.chat_outlined,
                bg: AppColors.successLight,
                fg: AppColors.whatsapp,
                onTap: onWhatsApp,
              ),
              const SizedBox(width: 6),
              _ActionIconPill(
                icon: Icons.call_outlined,
                bg: AppColors.infoLight,
                fg: AppColors.info,
                onTap: onCall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentFormSheet extends StatefulWidget {
  final GroupModel group;
  final EnrolledStudentView? existing;

  const _StudentFormSheet({required this.group, this.existing});

  @override
  State<_StudentFormSheet> createState() => _StudentFormSheetState();
}

class _StudentFormSheetState extends State<_StudentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _parentNameController;
  late final TextEditingController _parentPhoneController;
  late final TextEditingController _customPriceController;
  late final TextEditingController _notesController;
  PaymentMode? _customMode;
  bool _isExempt = false;
  bool _saving = false;
  late DateTime _enrolledOn;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.student.fullName ?? '');
    _parentNameController =
        TextEditingController(text: e?.student.parentName ?? '');
    _parentPhoneController =
        TextEditingController(text: e?.student.parentPhone ?? '');
    _customPriceController = TextEditingController(
      text: e?.enrollment.customPrice?.toString() ?? '',
    );
    _notesController = TextEditingController(text: e?.student.notes ?? '');
    _customMode = e?.enrollment.customPaymentMode;
    _isExempt = e?.enrollment.isExempt ?? false;
    _enrolledOn =
        DateTime.tryParse(e?.enrollment.enrolledOn ?? '') ?? DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _customPriceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final normalizedPhone =
        AppFormatters.normalizeAlgerianPhone(_parentPhoneController.text)!;
    final customPriceText = _customPriceController.text.replaceAll(' ', '');
    final customPrice =
        _isExempt || customPriceText.isEmpty ? null : int.tryParse(customPriceText);

    await AppRepository.instance.addOrUpdateStudentInGroup(
      groupId: widget.group.id!,
      existingStudent: widget.existing?.student,
      existingEnrollment: widget.existing?.enrollment,
      fullName: _nameController.text,
      parentName: _parentNameController.text,
      parentPhone: normalizedPhone,
      notes: _notesController.text,
      customPaymentMode: _customMode,
      customPrice: customPrice,
      isExempt: _isExempt,
      enrolledOn: AppFormatters.toIsoDate(_enrolledOn),
    );

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _pickEnrolledOn() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _enrolledOn,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _enrolledOn = picked);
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
                widget.existing == null ? 'إضافة تلميذ جديد' : 'تعديل بيانات التلميذ',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسم التلميذ',
                  hintText: 'مثال: أمين بلقاسم',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم التلميذ' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _parentNameController,
                decoration: const InputDecoration(
                  labelText: 'اسم الولي',
                  hintText: 'مثال: كريم بلقاسم',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم الولي' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _parentPhoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'هاتف الولي (جزائري)',
                  hintText: '0550\u202F41\u202F28\u202F19',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  if (v == null ||
                      AppFormatters.normalizeAlgerianPhone(v) == null) {
                    return 'أدخل رقماً جزائرياً صحيحاً (05 / 06 / 07 أو +213)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: const Text('تاريخ التسجيل في هذا الفوج'),
                subtitle: Text(AppFormatters.toIsoDate(_enrolledOn)),
                onTap: _pickEnrolledOn,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إعفاء من الدفع'),
                subtitle: const Text('لا يُحتسب ضمن المتأخرين أو المبالغ المستحقة'),
                value: _isExempt,
                activeThumbColor: AppColors.primary,
                onChanged: (val) => setState(() => _isExempt = val),
              ),
              if (!_isExempt) ...[
                TextFormField(
                  controller: _customPriceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'سعر خاص (اختياري — مثلاً تخفيض إخوة)',
                    hintText: '${widget.group.defaultPrice}',
                    suffixText: 'د.ج',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<PaymentMode?>(
                  initialValue: _customMode,
                  decoration: const InputDecoration(
                    labelText: 'نمط الدفع لهذا التلميذ',
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(
                        'افتراضي الفوج (${widget.group.defaultPaymentMode.label})',
                      ),
                    ),
                    const DropdownMenuItem(
                      value: PaymentMode.monthly,
                      child: Text('شهري'),
                    ),
                    const DropdownMenuItem(
                      value: PaymentMode.perSession,
                      child: Text('بالحصة'),
                    ),
                  ],
                  onChanged: (val) => setState(() => _customMode = val),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'جاري الحفظ...'
                      : widget.existing == null
                          ? 'إضافة التلميذ'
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

class _EditGroupQuickSheet extends StatefulWidget {
  final GroupModel group;

  const _EditGroupQuickSheet({required this.group});

  @override
  State<_EditGroupQuickSheet> createState() => _EditGroupQuickSheetState();
}

class _EditGroupQuickSheetState extends State<_EditGroupQuickSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _scheduleController;
  late final TextEditingController _priceController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.group.name);
    _scheduleController =
        TextEditingController(text: widget.group.scheduleText);
    _priceController =
        TextEditingController(text: widget.group.defaultPrice.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _scheduleController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final updated = GroupModel(
      id: widget.group.id,
      name: _nameController.text.trim(),
      subject: widget.group.subject,
      level: widget.group.level,
      scheduleText: _scheduleController.text.trim(),
      defaultPaymentMode: widget.group.defaultPaymentMode,
      defaultPrice:
          int.tryParse(_priceController.text.replaceAll(' ', '')) ??
              widget.group.defaultPrice,
      isArchived: widget.group.isArchived,
    );
    await AppRepository.instance.saveGroup(updated);
    if (!mounted) return;
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تعديل الفوج',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'اسم الفوج'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _scheduleController,
              decoration: const InputDecoration(labelText: 'أيام ووقت الحصة'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'السعر الافتراضي (د.ج)',
                suffixText: 'د.ج',
              ),
              validator: (v) {
                final parsed = int.tryParse((v ?? '').replaceAll(' ', ''));
                return (parsed == null || parsed <= 0) ? 'مبلغ غير صحيح' : null;
              },
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: const Text('حفظ التعديلات'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _SquareButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, color: AppColors.textPrimary, size: 20),
        ),
      ),
    );
  }
}

class _ActionIconPill extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _ActionIconPill({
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
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: fg, size: 20),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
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
