import 'package:material_ui/material_ui.dart';

import '../data/app_repository.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class ExpensesScreen extends StatefulWidget {
  final String? initialMonthKey;

  const ExpensesScreen({super.key, this.initialMonthKey});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late DateTime _selectedMonth;
  List<ExpenseModel> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final key = widget.initialMonthKey ?? AppFormatters.currentMonthKey();
    final parts = key.split('-');
    _selectedMonth = DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      int.tryParse(parts[1]) ?? DateTime.now().month,
      1,
    );
    _load();
  }

  String get _monthKey => AppFormatters.currentMonthKey(_selectedMonth);

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await AppRepository.instance.getExpensesForMonth(_monthKey);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    });
    _load();
  }

  Future<void> _openForm({ExpenseModel? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ExpenseFormSheet(
        existing: existing,
        defaultDate: '$_monthKey-${DateTime.now().day.toString().padLeft(2, '0')}',
      ),
    );
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _confirmDelete(ExpenseModel e) async {
    if (e.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف المصروف؟'),
        content: Text(
          '${e.title} • ${AppFormatters.formatDzd(e.amount)}',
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
      await AppRepository.instance.deleteExpense(e.id!);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<int>(0, (s, e) => s + e.amount);

    return Scaffold(
      appBar: AppBar(title: Text(S.expenses)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: Text('إضافة مصروف'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Card(
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          AppFormatters.formatMonthKey(_monthKey),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.dangerLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'إجمالي المصاريف:',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        AppFormatters.formatDzd(total),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.danger,
                        ),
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
                : _items.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد مصاريف مسجلة لهذا الشهر',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final e = _items[i];
                          return Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: AppColors.dangerLight,
                                child: Icon(
                                  Icons.trending_down,
                                  color: AppColors.danger,
                                ),
                              ),
                              title: Text(
                                e.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                '${e.category.label} • ${e.expenseDate}${e.note.isNotEmpty ? ' • ${e.note}' : ''}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppFormatters.formatDzd(e.amount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    onPressed: () => _confirmDelete(e),
                                  ),
                                ],
                              ),
                              onTap: () => _openForm(existing: e),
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

class _ExpenseFormSheet extends StatefulWidget {
  final ExpenseModel? existing;
  final String defaultDate;

  const _ExpenseFormSheet({this.existing, required this.defaultDate});

  @override
  State<_ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends State<_ExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _dateCtrl;
  late TextEditingController _noteCtrl;
  late ExpenseCategory _category;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl =
        TextEditingController(text: e != null ? e.amount.toString() : '');
    _dateCtrl =
        TextEditingController(text: e?.expenseDate ?? widget.defaultDate);
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? ExpenseCategory.supplies;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _dateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount =
        int.tryParse(_amountCtrl.text.replaceAll(' ', '').trim()) ?? 0;
    await AppRepository.instance.saveExpense(
      ExpenseModel(
        id: widget.existing?.id,
        title: _titleCtrl.text.trim(),
        amount: amount,
        expenseDate: _dateCtrl.text.trim(),
        category: _category,
        note: _noteCtrl.text.trim(),
        createdAt: widget.existing?.createdAt ?? '',
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? 'مصروف جديد'
                    : 'تعديل المصروف',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'اسم المصروف',
                  hintText: 'مثال: طباعة سلاسل',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'القيمة',
                  suffixText: AppFormatters.activeCurrencySymbol,
                ),
                validator: (v) {
                  final n = int.tryParse((v ?? '').replaceAll(' ', ''));
                  if (n == null || n <= 0) {
                    return 'أدخل قيمة صحيحة';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<ExpenseCategory>(
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: 'التصنيف',
                ),
                items: ExpenseCategory.values
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _dateCtrl,
                decoration: InputDecoration(
                  labelText: 'التاريخ (YYYY-MM-DD)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _save, child: Text(S.save)),
            ],
          ),
        ),
      ),
    );
  }
}
