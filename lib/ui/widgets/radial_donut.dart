import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/models.dart';
import '../../core/store.dart';

/// Monefy-inspired interactive radial donut chart surrounded by 1-tap category icons & % callouts.
class RadialDonut extends StatelessWidget {
  final ExpenseStore store;
  final ValueChanged<ExpenseCategory> onCategoryTap;

  const RadialDonut({
    super.key,
    required this.store,
    required this.onCategoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final byCat = store.expenseByCategory;
    final expenseCats = store.categories
        .where((c) => c.kind == TxnDirection.debit)
        .toList(growable: false);
    final totalExpense = store.periodExpensePaise;
    final totalIncome = store.periodIncomePaise;
    final cs = Theme.of(context).colorScheme;

    final sections = <PieChartSectionData>[];
    if (totalExpense == 0) {
      sections.add(
        PieChartSectionData(
          value: 1,
          color: cs.surfaceContainerHighest,
          radius: 22,
          showTitle: false,
        ),
      );
    } else {
      for (final cat in expenseCats) {
        final amt = byCat[cat.id] ?? 0;
        if (amt <= 0) continue;
        sections.add(
          PieChartSectionData(
            value: amt.toDouble(),
            color: Color(cat.colorValue),
            radius: 22,
            showTitle: false,
          ),
        );
      }
    }

    return SizedBox(
      height: 300,
      width: 300,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.min(constraints.maxWidth, constraints.maxHeight);
          final center = Offset(size / 2, size / 2);
          final ringRadius = size * 0.41;

          return Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size * 0.60,
                height: size * 0.60,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: size * 0.21,
                    startDegreeOffset: -90,
                    sections: sections,
                  ),
                  duration: const Duration(milliseconds: 350),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Spent',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  Text(
                    formatInr(totalExpense, hide: store.hideBalances),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFD93025),
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '+${formatInr(totalIncome, hide: store.hideBalances)}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF188038),
                        ),
                  ),
                ],
              ),
              for (var i = 0; i < expenseCats.length; i++)
                _buildCategoryNode(
                  context,
                  cat: expenseCats[i],
                  amountPaise: byCat[expenseCats[i].id] ?? 0,
                  totalExpense: totalExpense,
                  center: center,
                  radius: ringRadius,
                  angle: (-math.pi / 2) + (2 * math.pi * i / expenseCats.length),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCategoryNode(
    BuildContext context, {
    required ExpenseCategory cat,
    required int amountPaise,
    required int totalExpense,
    required Offset center,
    required double radius,
    required double angle,
  }) {
    final pct =
        totalExpense > 0 ? ((amountPaise * 100) / totalExpense).round() : 0;
    const nodeW = 54.0;
    const nodeH = 54.0;
    final x = center.dx + radius * math.cos(angle) - nodeW / 2;
    final y = center.dy + radius * math.sin(angle) - nodeH / 2;
    final color = Color(cat.colorValue);

    return Positioned(
      left: x,
      top: y,
      width: nodeW,
      height: nodeH,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: () => onCategoryTap(cat),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: amountPaise > 0
                    ? color.withValues(alpha: 0.16)
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
                border: Border.all(
                  color: amountPaise > 0 ? color : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Icon(cat.icon, size: 17, color: color),
            ),
            const SizedBox(height: 1),
            Text(
              pct > 0 ? '$pct%' : cat.name.split('/').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    fontWeight:
                        pct > 0 ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
