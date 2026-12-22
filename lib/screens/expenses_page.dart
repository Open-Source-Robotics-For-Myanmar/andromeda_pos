import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({
    required this.service,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final VoidCallback onDataChanged;

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  Future<List<Expense>>? _future;
  DateTime _month = DateTime.now();

  @override
  void initState() {
    super.initState();
    _future = widget.service.expenses();
  }

  Future<void> _reload() async {
    setState(() => _future = widget.service.expenses());
    await _future;
  }

  void _stepMonth(int direction) {
    setState(() {
      _month = DateTime(_month.year, _month.month + direction, 1);
    });
  }

  Future<void> _edit([Expense? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _ExpenseDialog(service: widget.service, existing: existing),
    );
    if (saved == true) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _delete(Expense expense) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete expense?',
      message: 'Delete "${expense.title}" (${formatCurrency(expense.amount)})?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteExpense(expense.id);
      widget.onDataChanged();
      await _reload();
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Expense>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final compact = useCompactLayout(context);
        final all = snapshot.data!;
        final filtered = all
            .where((expense) => isSameMonth(expense.createdAt, _month))
            .toList();
        final total = filtered.fold<double>(
          0,
          (sum, expense) => sum + expense.amount,
        );
        return RecordsPanel(
          maxWidth: 1040,
          header: [
            PageHeading(
              subtitle:
                  '${filtered.length} records in '
                  '${formatMonthYear(_month)} · '
                  'Total ${formatCurrency(total)}',
              actions: [
                FilledButton.icon(
                  key: const Key('add-expense-button'),
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add expense'),
                ),
              ],
            ),
            SizedBox(height: compact ? 10 : 16),
            Wrap(
              spacing: compact ? 8 : 12,
              runSpacing: compact ? 6 : 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Card(
                  elevation: 0,
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: () => _stepMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 110),
                          child: Text(
                            formatMonthYear(_month),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: () => _stepMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _month = DateTime.now()),
                  child: const Text('This month'),
                ),
              ],
            ),
            SizedBox(height: compact ? 10 : 16),
            MetricStrip(
              count: 2,
              builder: (context, index) => index == 0
                  ? MetricCard(
                      label: 'Expenses · ${formatMonthYear(_month)}',
                      value: formatCurrency(total),
                      helper: '${filtered.length} records',
                      icon: Icons.payments_outlined,
                      color: Colors.purple.shade600,
                    )
                  : MetricCard(
                      label: 'All-time expenses',
                      value: formatCurrency(
                        all.fold<double>(
                          0,
                          (sum, expense) => sum + expense.amount,
                        ),
                      ),
                      helper: '${all.length} records',
                      icon: Icons.receipt_long_outlined,
                    ),
            ),
            SizedBox(height: compact ? 12 : 18),
          ],
          body: RecordList(
            count: filtered.length,
            empty: Padding(
              padding: EdgeInsets.symmetric(
                vertical: useCompactLayout(context) ? 20 : 36,
              ),
              child: const EmptyHint(
                icon: Icons.payments_outlined,
                title: 'No expenses this month',
                message: 'Record rent, utilities, or other costs here.',
              ),
            ),
            builder: (context, index) => Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .tertiaryContainer,
                    child: Icon(
                      Icons.payments_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
                  ),
                  title: Text(
                    filtered[index].title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    [
                      formatDateTime(filtered[index].createdAt),
                      if (filtered[index].note.isNotEmpty) filtered[index].note,
                    ].join(' · '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatCurrency(filtered[index].amount),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        tooltip: 'Edit expense',
                        onPressed: () => _edit(filtered[index]),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Delete expense',
                        onPressed: () => _delete(filtered[index]),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
                if (index < filtered.length - 1) const Divider(height: 1),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({required this.service, this.existing});

  final PosService service;
  final Expense? existing;

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.existing?.title ?? '',
    );
    _amountController = TextEditingController(
      text: widget.existing == null
          ? ''
          : formatNumber(widget.existing!.amount),
    );
    _noteController = TextEditingController(text: widget.existing?.note ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveExpense(
        existing: widget.existing,
        title: _titleController.text,
        amount: double.parse(_amountController.text.trim().replaceAll(',', '')),
        note: _noteController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save expense: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.existing == null ? 'Add expense' : 'Edit expense'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorNotice(message: _error!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('expense-title'),
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter an expense title.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('expense-amount'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount *'),
                validator: (value) {
                  final parsed = double.tryParse(
                    (value ?? '').trim().replaceAll(',', ''),
                  );
                  if (parsed == null || parsed <= 0) {
                    return 'Enter an amount greater than zero.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-expense-button'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
