import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/store.dart';
import '../../core/upi_parser.dart';

/// Auto-captured GPay/UPI review inbox + ATM → Cash Transfer converter + Live Notification Simulator.
class ReviewScreen extends StatelessWidget {
  final ExpenseStore store;

  const ReviewScreen({super.key, required this.store});

  Future<void> _simulateGpay(BuildContext context, {bool atm = false}) async {
    final title = atm ? 'HDFC Bank Alert' : 'Swiggy Instamart';
    final body = atm
        ? 'Rs.1,500.00 withdrawn via ATM Cash WDL from A/c XX4321'
        : 'Paid ₹425.00 to Swiggy Instamart using Google Pay UPI';

    final parsed = UpiNotificationParser.parse(
      title: title,
      body: body,
      packageName: atm
          ? 'com.snapwork.hdfc'
          : 'com.google.android.apps.nbu.paisa.user',
    );
    if (parsed == null) return;
    final added = await store.ingestParsedNotification(parsed);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(added
            ? 'Captured & queued: ${parsed.merchant} (${formatInr(parsed.amountPaise)})'
            : 'Duplicate blocked within 120s window!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = store.pendingReviews;
    final debitCats = store.categories
        .where((c) => c.kind == TxnDirection.debit)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'UPI Auto-Capture Inbox',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Confirm GPay/bank alerts, teach auto-categories, or convert ATM withdrawals into Bank → Cash transfers.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _simulateGpay(context),
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('Simulate GPay Alert'),
            ),
            OutlinedButton.icon(
              onPressed: () => _simulateGpay(context, atm: true),
              icon: const Icon(Icons.local_atm_rounded, size: 18),
              label: const Text('Simulate ATM Alert'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (pending.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.verified_rounded,
                      size: 40, color: Color(0xFF188038)),
                  SizedBox(height: 8),
                  Text('All caught up! No pending GPay/UPI alerts.'),
                ],
              ),
            ),
          )
        else
          for (final t in pending)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            t.merchant,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          formatInr(t.amountPaise, hide: store.hideBalances),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: t.isAtmSuggestion
                                ? Colors.blueGrey
                                : const Color(0xFFD93025),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(t.note, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    if (t.isAtmSuggestion)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () =>
                                  store.convertAtmToCashTransfer(t.id),
                              icon: const Icon(Icons.swap_horiz_rounded),
                              label: const Text('Move to Cash Wallet'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => store.confirmReview(
                              t.id,
                              categoryId: 'bills',
                              learnRule: false,
                            ),
                            child: const Text('Keep Expense'),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in debitCats)
                            ActionChip(
                              avatar: Icon(c.icon,
                                  size: 14, color: Color(c.colorValue)),
                              label: Text(c.name),
                              backgroundColor: t.categoryId == c.id
                                  ? Color(c.colorValue).withValues(alpha: 0.18)
                                  : null,
                              onPressed: () => store.confirmReview(
                                t.id,
                                categoryId: c.id,
                                learnRule: true,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
