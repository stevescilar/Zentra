import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/analytics_models.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/pdf_export_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_pill.dart';
import '../../../core/widgets/zentra_card.dart';
import '../../../core/widgets/zentra_segmented_tabs.dart';
import '../view_models/analytics_view_model.dart';

class AnalyticsView extends StatelessWidget {
  const AnalyticsView({
    super.key,
    required this.viewModel,
    this.onSelectCategory,
  });

  final AnalyticsViewModel viewModel;
  final ValueChanged<String>? onSelectCategory;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final theme = Theme.of(context);
        final snap = viewModel.snapshot;
        final currency = viewModel.currency;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Analytics'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Export PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onSelected: (choice) async {
                  final res = choice == 'summary'
                      ? await viewModel.exportAnalyticsSummaryPdf()
                      : await viewModel.exportPeriodTransactionsPdf();
                  if (context.mounted) {
                    await showPdfExportResultDialog(
                      context: context,
                      result: res,
                      onShare: viewModel.sharePdf,
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'summary',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.analytics_outlined),
                      title: Text('Export Summary PDF'),
                      subtitle: Text('Period buckets & categories'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'transactions',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.receipt_long_outlined),
                      title: Text('Export Period Transactions PDF'),
                      subtitle: Text('Detailed ledger for range'),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                children: [
                  ZentraSegmentedTabs<AnalyticsGranularity>(
                    options: const [
                      ZentraTabOption(
                        value: AnalyticsGranularity.daily,
                        label: 'Daily',
                      ),
                      ZentraTabOption(
                        value: AnalyticsGranularity.monthly,
                        label: 'Monthly',
                      ),
                      ZentraTabOption(
                        value: AnalyticsGranularity.yearly,
                        label: 'Yearly',
                      ),
                    ],
                    selected: viewModel.granularity,
                    onChanged: viewModel.setGranularity,
                  ),
                  const SizedBox(height: 12),
                  ZentraCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous period',
                          onPressed: () => viewModel.stepPeriod(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: viewModel.resetToCurrent,
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                children: [
                                  Text(
                                    snap.rangeLabel,
                                    textAlign: TextAlign.center,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${snap.transactions.length} transactions • Tap to reset',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next period',
                          onPressed: () => viewModel.stepPeriod(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 680 ? 4 : 2;
                      final cards = [
                        _KpiTile(
                          label: 'Total Expense',
                          value: ZentraFormatters.compactMoney(
                            snap.totalExpense,
                            currency: currency,
                          ),
                          color: ZentraColors.expense,
                          icon: Icons.arrow_upward_rounded,
                        ),
                        _KpiTile(
                          label: 'Total Income',
                          value: ZentraFormatters.compactMoney(
                            snap.totalIncome,
                            currency: currency,
                          ),
                          color: ZentraColors.income,
                          icon: Icons.arrow_downward_rounded,
                        ),
                        _KpiTile(
                          label: 'Net Savings',
                          value: ZentraFormatters.compactMoney(
                            snap.netSavings,
                            currency: currency,
                          ),
                          subtitle:
                              '${(snap.savingsRate * 100).toStringAsFixed(0)}% rate',
                          color: snap.netSavings >= 0
                              ? theme.colorScheme.primary
                              : ZentraColors.expense,
                          icon: Icons.savings_rounded,
                        ),
                        _KpiTile(
                          label:
                              'Avg / ${snap.granularity == AnalyticsGranularity.daily ? 'Day' : (snap.granularity == AnalyticsGranularity.monthly ? 'Month' : 'Year')}',
                          value: ZentraFormatters.compactMoney(
                            snap.averageExpensePerBucket,
                            currency: currency,
                          ),
                          color: theme.colorScheme.secondary,
                          icon: Icons.speed_rounded,
                        ),
                      ];

                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cards.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 98,
                        ),
                        itemBuilder: (_, idx) => cards[idx],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  ZentraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${snap.granularity.label} Income vs Expense',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const _LegendDot(
                              color: ZentraColors.income,
                              label: 'In',
                            ),
                            const SizedBox(width: 10),
                            const _LegendDot(
                              color: ZentraColors.expense,
                              label: 'Out',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (snap.totalExpense == 0 && snap.totalIncome == 0)
                          const SizedBox(
                            height: 180,
                            child: EmptyState(
                              icon: Icons.bar_chart_rounded,
                              title: 'No activity in this range',
                              subtitle:
                                  'Switch periods or add transactions to visualize cashflow.',
                            ),
                          )
                        else
                          _CashflowBarChart(
                            buckets: snap.buckets,
                            currency: currency,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ZentraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Spending by Category',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (snap.topCategory != null)
                              MetricPill(
                                label:
                                    'Top: ${snap.topCategory!.category.name}',
                                color: Color(
                                  snap.topCategory!.category.colorValue,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (snap.categoryBreakdown.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: Text('No expenses recorded for this range.'),
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final pie = SizedBox(
                                height: 210,
                                child: PieChart(
                                  PieChartData(
                                    sectionsSpace: 2,
                                    centerSpaceRadius: 48,
                                    sections: snap.categoryBreakdown.map((c) {
                                      return PieChartSectionData(
                                        value: c.amount,
                                        color: Color(c.category.colorValue),
                                        radius: 44,
                                        title: c.percentage >= 0.08
                                            ? '${(c.percentage * 100).toStringAsFixed(0)}%'
                                            : '',
                                        titleStyle: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              );

                              final list = Column(
                                children: snap.categoryBreakdown.map((c) {
                                  final color = Color(c.category.colorValue);
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: onSelectCategory == null
                                          ? null
                                          : () => onSelectCategory!(
                                                c.category.id,
                                              ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 12,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: color,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    c.category.name,
                                                    style: theme
                                                        .textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${c.transactionCount} tx • ${(c.percentage * 100).toStringAsFixed(1)}%',
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                      color: theme.colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              ZentraFormatters.money(
                                                c.amount,
                                                currency: currency,
                                              ),
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (onSelectCategory != null) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );

                              if (constraints.maxWidth >= 640) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SizedBox(width: 240, child: pie),
                                    const SizedBox(width: 20),
                                    Expanded(child: list),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  pie,
                                  const SizedBox(height: 16),
                                  list,
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ZentraCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export ${snap.granularity.label} Report',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Save or share a formatted PDF report for ${snap.rangeLabel}.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () async {
                            final res =
                                await viewModel.exportAnalyticsSummaryPdf();
                            if (context.mounted) {
                              await showPdfExportResultDialog(
                                context: context,
                                result: res,
                                onShare: viewModel.sharePdf,
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 18,
                          ),
                          label: const Text('Export PDF'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CashflowBarChart extends StatelessWidget {
  const _CashflowBarChart({
    required this.buckets,
    required this.currency,
  });

  final List<PeriodBucket> buckets;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    double maxVal = 1000;
    for (final b in buckets) {
      maxVal = math.max(maxVal, math.max(b.expense, b.income));
    }
    final chartMaxY = maxVal * 1.18;

    return LayoutBuilder(
      builder: (context, constraints) {
        final minChartWidth = buckets.length * 28.0;
        final chartWidth = math.max(constraints.maxWidth, minChartWidth);

        final chart = SizedBox(
          width: chartWidth,
          height: 220,
          child: BarChart(
            BarChartData(
              maxY: chartMaxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.colorScheme.outline.withValues(alpha: 0.7),
                  strokeWidth: 1,
                  dashArray: const [4, 4],
                ),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final b = buckets[group.x];
                    final kind = rodIndex == 0 ? 'Income' : 'Expense';
                    return BarTooltipItem(
                      '${b.fullLabel}\n$kind: ${ZentraFormatters.money(rod.toY, currency: currency)}',
                      const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
                    getTitlesWidget: (value, meta) {
                      if (value == 0) return const SizedBox.shrink();
                      return Text(
                        ZentraFormatters.compactMoney(value, currency: ''),
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (idx < 0 || idx >= buckets.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          buckets[idx].label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: List.generate(buckets.length, (i) {
                final b = buckets[i];
                final barWidth = buckets.length > 20 ? 6.0 : 9.0;
                return BarChartGroupData(
                  x: i,
                  barsSpace: 3,
                  barRods: [
                    BarChartRodData(
                      toY: b.income,
                      color: ZentraColors.income,
                      width: barWidth,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                    BarChartRodData(
                      toY: b.expense,
                      color: ZentraColors.expense,
                      width: barWidth,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        );

        if (chartWidth > constraints.maxWidth) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: chart,
          );
        }
        return chart;
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.subtitle,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZentraCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
