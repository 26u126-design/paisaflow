import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/store.dart';

/// Adapts Wallet by BudgetBakers (Must/Need/Want bars), Cashew (category limits), & BeeCount (heatmap).
class AnalyticsScreen extends StatelessWidget {
  final ExpenseStore store;

  const AnalyticsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final natureMap = store.expenseByNature;
    final byCat = store.expenseByCategory;
    final total = math.max(1, store.periodExpensePaise);
    final now = DateTime.now();

    final sortedCats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'Interactive Insights',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),

        // BudgetBakers Must / Need / Want chart
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nature of Spending',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Must (Bills/Health/Groceries) · Need (Food/Travel) · Want (Fun/Shopping/Chai)',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 190,
                  child: BarChart(
                    BarChartData(
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(
                        show: true,
                        drawVerticalLine: false,
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, _) {
                              const labels = ['Must', 'Need', 'Want'];
                              final idx = value.toInt();
                              if (idx < 0 || idx >= labels.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  labels[idx],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        _natureBar(0, natureMap[SpendingNature.must] ?? 0,
                            const Color(0xFF1A73E8)),
                        _natureBar(1, natureMap[SpendingNature.need] ?? 0,
                            const Color(0xFF188038)),
                        _natureBar(2, natureMap[SpendingNature.want] ?? 0,
                            const Color(0xFFAB47BC)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // BeeCount-style 28-day Spending Heatmap
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '28-Day Spending Heatmap',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _HeatmapGrid(store: store, now: now),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Category breakdown bars
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Category Breakdown',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (sortedCats.isEmpty)
                  const Text('No expense data yet.')
                else
                  for (final entry in sortedCats) ...[
                    Builder(builder: (context) {
                      final cat = store.categoryById(entry.key);
                      final pct = entry.value / total;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(cat.icon,
                                    size: 18, color: Color(cat.colorValue)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '${(pct * 100).round()}% · ${formatInr(entry.value, hide: store.hideBalances)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: pct.clamp(0.0, 1.0),
                                minHeight: 8,
                                color: Color(cat.colorValue),
                                backgroundColor: Colors.grey.shade200,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  BarChartGroupData _natureBar(int x, int paise, Color color) =>
      BarChartGroupData(
        x: x,
        barRods: [
          BarChartRodData(
            toY: paise / 100.0,
            color: color,
            width: 34,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          ),
        ],
      );
}

class _HeatmapGrid extends StatelessWidget {
  final ExpenseStore store;
  final DateTime now;

  const _HeatmapGrid({required this.store, required this.now});

  @override
  Widget build(BuildContext context) {
    final days = List.generate(
      28,
      (i) => DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 27 - i)),
    );
    final spendByDay = <String, int>{};
    var maxSpend = 1;
    for (final t in store.transactions) {
      if (t.direction != TxnDirection.debit || t.isAtmSuggestion) continue;
      final key = '${t.occurredAt.year}-${t.occurredAt.month}-${t.occurredAt.day}';
      spendByDay[key] = (spendByDay[key] ?? 0) + t.amountPaise;
      if (spendByDay[key]! > maxSpend) maxSpend = spendByDay[key]!;
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: days.length,
      itemBuilder: (context, i) {
        final d = days[i];
        final key = '${d.year}-${d.month}-${d.day}';
        final amt = spendByDay[key] ?? 0;
        final intensity = amt == 0 ? 0.0 : (amt / maxSpend).clamp(0.18, 1.0);
        final color = amt == 0
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Color.lerp(
                const Color(0xFFB7E4C7),
                const Color(0xFF0B6E4F),
                intensity,
              )!;

        return Tooltip(
          message: '${d.day}/${d.month}: ${formatInr(amt, hide: store.hideBalances)}',
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${d.day}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: intensity > 0.55 ? Colors.white : null,
              ),
            ),
          ),
        );
      },
    );
  }
}
