import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models.dart';
import '../../core/store.dart';
import '../widgets/calculator_sheet.dart';
import '../widgets/radial_donut.dart';

class HomeScreen extends StatelessWidget {
  final ExpenseStore store;
  final VoidCallback onOpenReview;

  const HomeScreen({
    super.key,
    required this.store,
    required this.onOpenReview,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pace = store.computeBudgetPace();
    final recent = store.filteredTransactions.take(15).toList();
    final pendingCount = store.pendingReviews.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Top header with total balance + privacy eye toggle
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.selectedAccountId == null
                        ? 'Total Liquid Balance'
                        : store.accountById(store.selectedAccountId!).name,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  Text(
                    formatInr(store.totalBalancePaise,
                        hide: store.hideBalances),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: store.hideBalances ? 'Show balances' : 'Hide balances',
              onPressed: store.toggleHideBalances,
              icon: Icon(store.hideBalances
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Cashew-style horizontal account pills
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: store.selectedAccountId == null,
                  onSelected: (_) => store.selectAccount(null),
                ),
              ),
              for (final acc in store.accounts)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(acc.icon, size: 16, color: Color(acc.colorValue)),
                    label: Text(
                      '${acc.name} · ${formatInr(acc.balancePaise, hide: store.hideBalances)}',
                    ),
                    selected: store.selectedAccountId == acc.id,
                    onSelected: (_) => store.selectAccount(acc.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Pending GPay/UPI notification banner
        if (pendingCount > 0)
          Card(
            color: cs.primaryContainer,
            child: ListTile(
              leading: Icon(Icons.notifications_active_rounded,
                  color: cs.onPrimaryContainer),
              title: Text(
                '$pendingCount GPay/UPI alert${pendingCount > 1 ? 's' : ''} to review',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: cs.onPrimaryContainer,
                ),
              ),
              subtitle: Text(
                'Auto-captured on-device · tap to categorize or convert ATM',
                style: TextStyle(color: cs.onPrimaryContainer),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenReview,
            ),
          ),
        if (pendingCount > 0) const SizedBox(height: 10),

        // Buckwheat + Cashew today-paced budget card
        _BudgetPaceCard(pace: pace, hide: store.hideBalances),
        const SizedBox(height: 12),

        // Period switcher + Monefy radial donut
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              children: [
                SegmentedButton<TimeFilter>(
                  segments: const [
                    ButtonSegment(value: TimeFilter.day, label: Text('Day')),
                    ButtonSegment(value: TimeFilter.week, label: Text('Week')),
                    ButtonSegment(value: TimeFilter.month, label: Text('Month')),
                  ],
                  selected: {store.timeFilter},
                  onSelectionChanged: (s) => store.setTimeFilter(s.first),
                ),
                const SizedBox(height: 8),
                Center(
                  child: RadialDonut(
                    store: store,
                    onCategoryTap: (cat) => CalculatorSheet.show(
                      context,
                      store: store,
                      direction: TxnDirection.debit,
                      accountId: store.selectedAccountId ?? 'cash',
                      categoryId: cat.id,
                    ),
                  ),
                ),
                Text(
                  'Tap any category icon on the ring to quick-log',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                // Ultra-fast Cash / UPI / Income action row
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF188038),
                        ),
                        onPressed: () => CalculatorSheet.show(
                          context,
                          store: store,
                          direction: TxnDirection.debit,
                          accountId: 'cash',
                        ),
                        icon: const Icon(Icons.payments_rounded, size: 18),
                        label: const Text('- Cash'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => CalculatorSheet.show(
                          context,
                          store: store,
                          direction: TxnDirection.debit,
                          accountId: 'upi_bank',
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: const Text('- UPI'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Add Income',
                      onPressed: () => CalculatorSheet.show(
                        context,
                        store: store,
                        direction: TxnDirection.credit,
                        accountId: 'upi_bank',
                      ),
                      icon: const Icon(Icons.add_rounded,
                          color: Color(0xFF188038)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Recent transactions
        Text(
          'Recent Activity',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (recent.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No transactions in this period yet.'),
              ),
            ),
          )
        else
          for (final t in recent) _TxnTile(txn: t, store: store),
      ],
    );
  }
}

class _BudgetPaceCard extends StatelessWidget {
  final BudgetPace pace;
  final bool hide;

  const _BudgetPaceCard({required this.pace, required this.hide});

  @override
  Widget build(BuildContext context) {
    final overPace = pace.progress > pace.expectedProgress + 0.08;
    final barColor = pace.progress >= 1.0
        ? const Color(0xFFD93025)
        : overPace
            ? const Color(0xFFFB8C00)
            : const Color(0xFF188038);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  pace.remainingPaise >= 0
                      ? '${formatInr(pace.dailySafePaise, hide: hide)} / day safe'
                      : 'Over budget by ${formatInr(-pace.remainingPaise, hide: hide)}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: barColor,
                      ),
                ),
                Text(
                  '${pace.daysLeft}d left',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final fillW = w * pace.progress.clamp(0.0, 1.0);
                final todayX =
                    (w * pace.expectedProgress.clamp(0.0, 1.0)) - 1.5;

                return SizedBox(
                  height: 18,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        height: 10,
                        width: fillW,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      Positioned(
                        left: todayX.clamp(0.0, w - 3),
                        child: Container(
                          width: 3,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.onSurface,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Spent ${formatInr(pace.spentPaise, hide: hide)} of ${formatInr(pace.budgetPaise, hide: hide)}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  'Today marker ↑',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TxnTile extends StatelessWidget {
  final ExpenseTxn txn;
  final ExpenseStore store;

  const _TxnTile({required this.txn, required this.store});

  @override
  Widget build(BuildContext context) {
    final cat = store.categoryById(txn.categoryId);
    final acc = store.accountById(txn.accountId);
    final df = DateFormat('d MMM · h:mm a');
    final isCredit = txn.direction == TxnDirection.credit;
    final isTransfer = txn.direction == TxnDirection.transfer;
    final amountColor = isTransfer
        ? Colors.blueGrey
        : isCredit
            ? const Color(0xFF188038)
            : const Color(0xFFD93025);
    final prefix = isTransfer ? '⇄ ' : (isCredit ? '+' : '-');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Color(cat.colorValue).withValues(alpha: 0.14),
          child: Icon(cat.icon, color: Color(cat.colorValue), size: 20),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                txn.merchant,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (txn.source == TxnSource.manualCash) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF188038).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'CASH',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF188038),
                  ),
                ),
              ),
            ] else if (txn.source == TxnSource.notification) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A73E8).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'UPI',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A73E8),
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text('${acc.name} · ${df.format(txn.occurredAt)}'),
        trailing: Text(
          '$prefix${formatInr(txn.amountPaise, hide: store.hideBalances)}',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: amountColor,
          ),
        ),
      ),
    );
  }
}
