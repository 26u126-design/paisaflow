import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/store.dart';
import '../../core/upi_parser.dart';

/// Ivy Wallet + Monefy inspired amount-first calculator keypad for ultra-fast Cash & UPI entry.
class CalculatorSheet extends StatefulWidget {
  final ExpenseStore store;
  final TxnDirection initialDirection;
  final String initialAccountId;
  final String? initialCategoryId;

  const CalculatorSheet({
    super.key,
    required this.store,
    this.initialDirection = TxnDirection.debit,
    this.initialAccountId = 'cash',
    this.initialCategoryId,
  });

  static Future<void> show(
    BuildContext context, {
    required ExpenseStore store,
    TxnDirection direction = TxnDirection.debit,
    String accountId = 'cash',
    String? categoryId,
  }) =>
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => CalculatorSheet(
          store: store,
          initialDirection: direction,
          initialAccountId: accountId,
          initialCategoryId: categoryId,
        ),
      );

  @override
  State<CalculatorSheet> createState() => _CalculatorSheetState();
}

class _CalculatorSheetState extends State<CalculatorSheet> {
  String _expr = '';
  late TxnDirection _direction;
  late String _accountId;
  late String _categoryId;
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _direction = widget.initialDirection;
    _accountId = widget.initialAccountId;
    _categoryId = widget.initialCategoryId ??
        (_direction == TxnDirection.credit ? 'income' : 'food');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  double? get _evaluated => MathEvaluator.evaluate(_expr);

  void _tapKey(String k) {
    setState(() {
      if (k == 'C') {
        _expr = '';
      } else if (k == '⌫') {
        if (_expr.isNotEmpty) {
          _expr = _expr.substring(0, _expr.length - 1);
        }
      } else {
        _expr += k;
      }
    });
  }

  void _addQuickAmount(int rupees) {
    final current = _evaluated ?? 0;
    final next = current + rupees;
    setState(() {
      _expr = next % 1 == 0 ? next.toInt().toString() : next.toStringAsFixed(2);
    });
  }

  Future<void> _save() async {
    final val = _evaluated;
    if (val == null || val <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount first')),
      );
      return;
    }
    final cat = widget.store.categoryById(_categoryId);
    final acc = widget.store.accountById(_accountId);
    final note = _noteCtrl.text.trim();
    final txn = ExpenseTxn(
      id: 'manual_${DateTime.now().microsecondsSinceEpoch}',
      amountPaise: (val * 100).round(),
      direction: _direction,
      accountId: _accountId,
      categoryId: _direction == TxnDirection.credit ? 'income' : _categoryId,
      merchant: note.isNotEmpty ? note : cat.name,
      note: note.isNotEmpty ? note : '${acc.name} quick entry',
      source: _accountId == 'cash' ? TxnSource.manualCash : TxnSource.manualUpi,
      occurredAt: DateTime.now(),
    );
    await widget.store.addTransaction(txn);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final eval = _evaluated;
    final showPreview = _expr.contains('+') ||
        _expr.contains('-') ||
        _expr.contains('×') ||
        _expr.contains('÷');
    final debitCats =
        widget.store.categories.where((c) => c.kind == TxnDirection.debit);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 12,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Wallet + Direction row
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final acc in widget.store.accounts)
                    ChoiceChip(
                      avatar: Icon(acc.icon, size: 16),
                      label: Text(acc.name),
                      selected: _accountId == acc.id,
                      onSelected: (_) => setState(() => _accountId = acc.id),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // Big amount display
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _expr.isEmpty ? '₹ 0' : '₹ $_expr',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: _direction == TxnDirection.credit
                                ? const Color(0xFF188038)
                                : const Color(0xFFD93025),
                          ),
                    ),
                    if (showPreview && eval != null)
                      Text(
                        '= ${formatInr((eval * 100).round())}',
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(color: cs.primary),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Quick cash add pills
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final amt in const [20, 50, 100, 500])
                    ActionChip(
                      label: Text('+₹$amt'),
                      onPressed: () => _addQuickAmount(amt),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // Category strip (for expenses)
              if (_direction == TxnDirection.debit)
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in debitCats)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: Icon(c.icon,
                                size: 15, color: Color(c.colorValue)),
                            label: Text(c.name),
                            selected: _categoryId == c.id,
                            onSelected: (_) =>
                                setState(() => _categoryId = c.id),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: _accountId == 'cash'
                      ? 'Note (e.g. Chai, Auto, Vegetables)'
                      : 'Merchant or note (e.g. Swiggy, Metro)',
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Calculator keypad
              for (final row in const [
                ['7', '8', '9', '÷'],
                ['4', '5', '6', '×'],
                ['1', '2', '3', '-'],
                ['.', '0', '⌫', '+'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      for (final key in row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => _tapKey(key),
                              child: Text(
                                key,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: () => _tapKey('C'),
                    child: const Text('Clear'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _save,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        _direction == TxnDirection.credit
                            ? 'Save Income'
                            : _accountId == 'cash'
                                ? 'Save Cash Expense'
                                : 'Save Expense',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
