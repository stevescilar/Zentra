import 'package:flutter/material.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../domain/models/transaction_item.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/zentra_card.dart';
import '../../../core/widgets/zentra_segmented_tabs.dart';
import '../view_models/home_view_model.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.viewModel,
    required this.repository,
    required this.onNavigateTab,
    required this.onNavigatePlanSegment,
    required this.onQuickAdd,
    required this.onOpenExport,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final HomeViewModel viewModel;
  final FinanceRepository repository;
  final void Function(int index) onNavigateTab;
  final void Function(int segment) onNavigatePlanSegment;
  final void Function(TransactionType type) onQuickAdd;
  final VoidCallback onOpenExport;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final theme = Theme.of(context);
        final currency = viewModel.currency;
        final monthExpense = viewModel.currentMonthExpense;
        final monthIncome = viewModel.currentMonthIncome;
        final netMonth = monthIncome - monthExpense;
        final hide = viewModel.hideBalances;
        String mask(String real) => hide ? '$currency ••••••' : real;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset(
                    'assets/icon/zentra_logo.png',
                    width: 26,
                    height: 26,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 9),
                const Text('Zentra'),
              ],
            ),
            actions: [
              IconButton(
                tooltip: hide ? 'Show balances' : 'Hide balances',
                icon: Icon(
                  hide
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                ),
                onPressed: viewModel.toggleHideBalances,
              ),
              IconButton(
                tooltip: 'Export PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 21),
                onPressed: onOpenExport,
              ),
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.tune_rounded, size: 21),
                onPressed: () => _showSettingsSheet(context),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: RefreshIndicator(
                onRefresh: () async {
                  final summary = await viewModel.pullToSync();
                  if (context.mounted && summary.matchedCount > 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Synced ${summary.matchedCount} SMS alert(s) (${summary.autoAllocatedCount} auto, ${summary.pendingReviewCount} review)',
                        ),
                      ),
                    );
                  }
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 104),
                  children: [
                    _HeroNetWorthCard(
                      currency: currency,
                      netWorth: viewModel.totalNetWorth,
                      monthIncome: monthIncome,
                      monthExpense: monthExpense,
                      todayExpense: viewModel.todayExpense,
                      netMonth: netMonth,
                      hideBalances: hide,
                      onTogglePrivacy: viewModel.toggleHideBalances,
                      onAddExpense: () => onQuickAdd(TransactionType.expense),
                      onAddIncome: () => onQuickAdd(TransactionType.income),
                    ),
                    if (viewModel.pendingSmsCount > 0) ...[
                      const SizedBox(height: 12),
                      ZentraCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        borderColor:
                            ZentraColors.warning.withValues(alpha: 0.45),
                        onTap: () => onNavigateTab(4),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: ZentraColors.warning,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${viewModel.pendingSmsCount} SMS alert${viewModel.pendingSmsCount == 1 ? '' : 's'} waiting for review',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              'Review',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: ZentraColors.warning,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: ZentraColors.warning,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionHeader(
                      title: 'Wallets',
                      actionLabel: 'Manage',
                      onAction: () => onNavigatePlanSegment(4),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: viewModel.wallets.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final w = viewModel.wallets[index];
                          final color = Color(w.colorValue);
                          return SizedBox(
                            width: 162,
                            child: ZentraCard(
                              padding: const EdgeInsets.all(13),
                              onTap: () => onNavigateTab(1),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          w.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    mask(
                                      ZentraFormatters.money(
                                        w.balance,
                                        currency: w.currency,
                                      ),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader(
                      title: 'Budgets',
                      actionLabel: 'All',
                      onAction: () => onNavigatePlanSegment(0),
                    ),
                    const SizedBox(height: 8),
                    if (viewModel.currentMonthBudgets.isEmpty)
                      ZentraCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'No monthly budgets set.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => onNavigatePlanSegment(0),
                              child: const Text('Create'),
                            ),
                          ],
                        ),
                      )
                    else
                      _GroupedCard(
                        children: viewModel.currentMonthBudgets
                            .take(3)
                            .map((b) {
                              final color = b.isOverBudget
                                  ? ZentraColors.expense
                                  : (b.isNearLimit
                                      ? ZentraColors.warning
                                      : ZentraColors.income);
                              return InkWell(
                                onTap: () => onNavigatePlanSegment(0),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              b.budget.name,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            hide
                                                ? '${(b.ratio * 100).toStringAsFixed(0)}%'
                                                : '${ZentraFormatters.compactMoney(b.spent, currency: currency)} / ${ZentraFormatters.compactMoney(b.budget.limitAmount, currency: currency)}',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: color,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: b.clampedProgress,
                                          minHeight: 5,
                                          backgroundColor: theme
                                              .colorScheme.onSurface
                                              .withValues(alpha: 0.08),
                                          valueColor:
                                              AlwaysStoppedAnimation(color),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            })
                            .toList(),
                      ),
                    const SizedBox(height: 20),
                    _SectionHeader(
                      title: 'Upcoming Bills',
                      actionLabel: 'Manage',
                      onAction: () => onNavigatePlanSegment(1),
                    ),
                    const SizedBox(height: 8),
                    if (viewModel.upcomingBills.isEmpty)
                      ZentraCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'All bills settled.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => onNavigatePlanSegment(1),
                              child: const Text('Add Bill'),
                            ),
                          ],
                        ),
                      )
                    else
                      _GroupedCard(
                        children: viewModel.upcomingBills.map((bill) {
                          final color = bill.isOverdue
                              ? ZentraColors.expense
                              : (bill.isDueSoon
                                  ? ZentraColors.warning
                                  : theme.colorScheme.onSurfaceVariant);
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bill.title,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${ZentraFormatters.dueLabel(bill.daysUntilDue, bill.isPaid)} · ${mask(ZentraFormatters.money(bill.amount, currency: currency))}',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: color,
                                          fontWeight: bill.isOverdue ||
                                                  bill.isDueSoon
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () => viewModel.markBillPaid(bill),
                                  child: const Text(
                                    'Pay',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    if (viewModel.activeLoans.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(
                        title: 'Loan Bills',
                        actionLabel: 'Manage',
                        onAction: () => onNavigatePlanSegment(2),
                      ),
                      const SizedBox(height: 8),
                      _GroupedCard(
                        children: viewModel.activeLoans.map((loan) {
                          final color = loan.isOverdue
                              ? ZentraColors.expense
                              : (loan.isDueSoon
                                  ? ZentraColors.warning
                                  : theme.colorScheme.onSurfaceVariant);
                          return InkWell(
                            onTap: () => onNavigatePlanSegment(2),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          loan.title,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${ZentraFormatters.dueLabel(loan.daysUntilDue, loan.isSettled)} · Bal ${mask(ZentraFormatters.compactMoney(loan.remainingBalance, currency: currency))}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () => viewModel.payLoanInstallment(
                                      loan: loan,
                                      amount: loan.installmentAmount >
                                              loan.remainingBalance
                                          ? loan.remainingBalance
                                          : loan.installmentAmount,
                                      sourceWalletId: loan.walletId,
                                    ),
                                    child: Text(
                                      'Pay ${mask(ZentraFormatters.compactMoney(loan.installmentAmount, currency: ''))}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    if (viewModel.topGoals.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _SectionHeader(
                        title: 'Savings Goals',
                        actionLabel: 'All',
                        onAction: () => onNavigatePlanSegment(3),
                      ),
                      const SizedBox(height: 8),
                      _GroupedCard(
                        children: viewModel.topGoals.map((goal) {
                          final color = Color(goal.colorValue);
                          return InkWell(
                            onTap: () => onNavigatePlanSegment(3),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          goal.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        hide
                                            ? '${(goal.progress * 100).toStringAsFixed(0)}%'
                                            : '${ZentraFormatters.compactMoney(goal.currentAmount, currency: currency)} / ${ZentraFormatters.compactMoney(goal.targetAmount, currency: currency)}',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: goal.progress,
                                      minHeight: 5,
                                      backgroundColor: theme
                                          .colorScheme.onSurface
                                          .withValues(alpha: 0.08),
                                      valueColor: AlwaysStoppedAnimation(color),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionHeader(
                      title: 'Recent Activity',
                      actionLabel: 'See All',
                      onAction: () => onNavigateTab(1),
                    ),
                    const SizedBox(height: 8),
                    if (viewModel.recentTransactions.isEmpty)
                      ZentraCard(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: Text(
                              'No transactions yet. Tap + or pull to sync SMS.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      _GroupedCard(
                        children: viewModel.recentTransactions.map((tx) {
                          final cat = viewModel.categoriesById[tx.categoryId];
                          final isExpense = tx.type == TransactionType.expense;
                          final isIncome = tx.type == TransactionType.income;
                          final amtColor = isIncome
                              ? ZentraColors.income
                              : theme.colorScheme.onSurface;

                          return InkWell(
                            onTap: () => onNavigateTab(1),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.05),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      ZentraIcons.fromCode(
                                        cat?.iconCode ?? 0xe57a,
                                      ),
                                      color: theme.colorScheme.onSurfaceVariant,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tx.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '${cat?.name ?? 'General'} · ${ZentraFormatters.relativeDate(tx.date)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    mask(
                                      ZentraFormatters.money(
                                        isExpense
                                            ? -tx.effectiveAmount
                                            : tx.amount,
                                        currency: currency,
                                        signed: isIncome,
                                      ),
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: amtColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showSettingsSheet(BuildContext context) async {
    const currencies = ['KES', 'USD', 'EUR', 'GBP', 'INR', 'UGX', 'TZS'];
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: repository,
          builder: (ctx, _) {
            final theme = Theme.of(ctx);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Zentra Settings',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: repository.currency,
                    decoration: const InputDecoration(
                      labelText: 'Display Currency',
                    ),
                    items: currencies
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) repository.setSetting('currency', val);
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Appearance',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ZentraSegmentedTabs<ThemeMode>(
                    options: const [
                      ZentraTabOption(
                        value: ThemeMode.system,
                        label: 'System',
                      ),
                      ZentraTabOption(
                        value: ThemeMode.light,
                        label: 'Light',
                      ),
                      ZentraTabOption(
                        value: ThemeMode.dark,
                        label: 'Dark',
                      ),
                    ],
                    selected: themeMode,
                    onChanged: (mode) {
                      onThemeModeChanged(mode);
                      Navigator.pop(ctx);
                    },
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.cleaning_services_outlined,
                      color: ZentraColors.expense,
                    ),
                    title: const Text('Start Fresh (Clear Sample & Ledger Data)'),
                    subtitle: const Text(
                      'Keeps your wallets, categories, and SMS rules',
                    ),
                    onTap: () async {
                      await viewModel.clearDemoData();
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Cleared transactions, budgets & bills.'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final dividerColor = Theme.of(context).colorScheme.outline;
    return ZentraCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(height: 1, thickness: 1, color: dividerColor),
          ],
        ],
      ),
    );
  }
}

class _HeroNetWorthCard extends StatelessWidget {
  const _HeroNetWorthCard({
    required this.currency,
    required this.netWorth,
    required this.monthIncome,
    required this.monthExpense,
    required this.todayExpense,
    required this.netMonth,
    required this.hideBalances,
    required this.onTogglePrivacy,
    required this.onAddExpense,
    required this.onAddIncome,
  });

  final String currency;
  final double netWorth;
  final double monthIncome;
  final double monthExpense;
  final double todayExpense;
  final double netMonth;
  final bool hideBalances;
  final VoidCallback onTogglePrivacy;
  final VoidCallback onAddExpense;
  final VoidCallback onAddIncome;

  @override
  Widget build(BuildContext context) {
    String mask(String real) => hideBalances ? '$currency ••••••' : real;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF141417),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF27272A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Total Net Worth',
                style: TextStyle(
                  color: Color(0xFFA1A1AA),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onTogglePrivacy,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    hideBalances
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 15,
                    color: const Color(0xFFA1A1AA),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'Today ${mask(ZentraFormatters.compactMoney(todayExpense, currency: currency))}',
                style: const TextStyle(
                  color: Color(0xFFA1A1AA),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            mask(ZentraFormatters.money(netWorth, currency: currency)),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 31,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.9,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFF27272A)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroStat(
                  label: 'Income',
                  value: mask(
                    ZentraFormatters.compactMoney(
                      monthIncome,
                      currency: currency,
                    ),
                  ),
                  valueColor: const Color(0xFF4ADE80),
                ),
              ),
              Expanded(
                child: _HeroStat(
                  label: 'Expenses',
                  value: mask(
                    ZentraFormatters.compactMoney(
                      monthExpense,
                      currency: currency,
                    ),
                  ),
                  valueColor: const Color(0xFFFCA5A5),
                ),
              ),
              Expanded(
                child: _HeroStat(
                  label: 'Net flow',
                  value: mask(
                    ZentraFormatters.compactMoney(
                      netMonth,
                      currency: currency,
                    ),
                  ),
                  valueColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF141417),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onAddExpense,
                  child: const Text(
                    '+ Expense',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF3F3F46)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onAddIncome,
                  child: const Text(
                    '+ Income',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFFA1A1AA),
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: valueColor,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAction,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              actionLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
