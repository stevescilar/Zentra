import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../domain/id_generator.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/bill_reminder.dart';
import '../../../../domain/models/budget.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/savings_goal.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/pdf_export_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_pill.dart';
import '../../../core/widgets/zentra_bottom_sheet.dart';
import '../../../core/widgets/zentra_card.dart';
import '../../../core/widgets/zentra_segmented_tabs.dart';
import '../view_models/planning_view_model.dart';
import 'loans_tab.dart';

class PlanningView extends StatelessWidget {
  const PlanningView({super.key, required this.viewModel});

  final PlanningViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Budgets & Bills'),
            actions: [
              IconButton(
                tooltip: 'Export Budgets, Bills & Loans PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () async {
                  final res = await vm.exportPlanningPdf();
                  if (context.mounted) {
                    await showPdfExportResultDialog(
                      context: context,
                      result: res,
                      onShare: vm.sharePdf,
                    );
                  }
                },
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: ZentraSegmentedTabs<int>(
                      scrollable: true,
                      options: const [
                        ZentraTabOption(value: 0, label: 'Budgets'),
                        ZentraTabOption(value: 1, label: 'Bills'),
                        ZentraTabOption(value: 2, label: 'Loans'),
                        ZentraTabOption(value: 3, label: 'Goals'),
                        ZentraTabOption(value: 4, label: 'Wallets'),
                      ],
                      selected: vm.selectedSegment,
                      onChanged: vm.setSegment,
                    ),
                  ),
                  Expanded(
                    child: switch (vm.selectedSegment) {
                      0 => _BudgetsTab(vm: vm),
                      1 => _BillsTab(vm: vm),
                      2 => LoansTab(vm: vm),
                      3 => _GoalsTab(vm: vm),
                      _ => _WalletsTab(vm: vm),
                    },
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

class _BudgetsTab extends StatelessWidget {
  const _BudgetsTab({required this.vm});

  final PlanningViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = vm.monthBudgets;
    final monthLabel = DateFormat('MMMM yyyy')
        .format(DateTime(vm.selectedYear, vm.selectedMonth, 1));

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        ZentraCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => vm.stepMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => vm.stepMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Active Budgets (${items.length})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showBudgetDialog(context, vm),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Budget'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(
            icon: Icons.account_balance_wallet_outlined,
            title: 'No budgets for $monthLabel',
            subtitle:
                'Set a monthly spending cap or category limit to stay on track.',
            action: FilledButton(
              onPressed: () => _showBudgetDialog(context, vm),
              child: const Text('Create Budget'),
            ),
          )
        else
          ...items.map((item) {
            final statusColor = item.isOverBudget
                ? ZentraColors.expense
                : (item.isNearLimit
                    ? ZentraColors.warning
                    : ZentraColors.income);
            final iconCode = item.category?.iconCode ??
                Icons.pie_chart_rounded.codePoint;
            final catColor = Color(
              item.category?.colorValue ?? ZentraColors.emerald.toARGB32(),
            );

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ZentraCard(
                onTap: () =>
                    _showBudgetDialog(context, vm, existing: item.budget),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: catColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            ZentraIcons.fromCode(iconCode),
                            color: catColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.budget.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                item.category?.name ?? 'All Monthly Expenses',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        MetricPill(
                          label: '${(item.ratio * 100).toStringAsFixed(0)}%',
                          color: statusColor,
                        ),
                        IconButton(
                          tooltip: 'Delete budget',
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          onPressed: () => vm.deleteBudget(item.budget.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: item.clampedProgress,
                        minHeight: 9,
                        backgroundColor:
                            statusColor.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(statusColor),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Spent: ${ZentraFormatters.money(item.spent, currency: vm.currency)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          item.remaining >= 0
                              ? '${ZentraFormatters.money(item.remaining, currency: vm.currency)} left of ${ZentraFormatters.compactMoney(item.budget.limitAmount, currency: vm.currency)}'
                              : 'Over by ${ZentraFormatters.money(item.remaining.abs(), currency: vm.currency)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _BillsTab extends StatelessWidget {
  const _BillsTab({required this.vm});

  final PlanningViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bills = vm.bills;
    final cats = vm.categoriesById;
    final wallets = vm.walletsById;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        ZentraCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upcoming Bills Total',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ZentraFormatters.money(
                        vm.totalUpcomingBillsAmount,
                        currency: vm.currency,
                      ),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (vm.overdueBillsCount > 0) ...[
                      const SizedBox(height: 6),
                      MetricPill(
                        label: '${vm.overdueBillsCount} overdue',
                        color: ZentraColors.expense,
                        icon: Icons.warning_amber_rounded,
                      ),
                    ],
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showBillDialog(context, vm),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Bill'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (bills.isEmpty)
          EmptyState(
            icon: Icons.receipt_rounded,
            title: 'No bills scheduled',
            subtitle:
                'Track rent, KPLC tokens, internet, and subscriptions with due-date alerts.',
            action: FilledButton(
              onPressed: () => _showBillDialog(context, vm),
              child: const Text('Add First Bill'),
            ),
          )
        else
          ...bills.map((bill) {
            final cat = cats[bill.categoryId];
            final wallet = wallets[bill.walletId];
            final badgeColor = bill.isPaid
                ? ZentraColors.income
                : (bill.isOverdue
                    ? ZentraColors.expense
                    : (bill.isDueSoon
                        ? ZentraColors.warning
                        : theme.colorScheme.primary));

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZentraCard(
                onTap: () => _showBillDialog(context, vm, existing: bill),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Color(cat?.colorValue ?? 0xFF0D9488)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            ZentraIcons.fromCode(
                              cat?.iconCode ?? Icons.receipt_rounded.codePoint,
                            ),
                            color: Color(cat?.colorValue ?? 0xFF0D9488),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bill.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${bill.frequency.label} • ${wallet?.name ?? 'Wallet'} • ${ZentraFormatters.shortDate(bill.dueDate)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          ZentraFormatters.money(
                            bill.amount,
                            currency: vm.currency,
                          ),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        MetricPill(
                          label: ZentraFormatters.dueLabel(
                            bill.daysUntilDue,
                            bill.isPaid,
                          ),
                          color: badgeColor,
                        ),
                        if (bill.paybillOrAccount != null &&
                            bill.paybillOrAccount!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              bill.paybillOrAccount!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ] else
                          const Spacer(),
                        if (!bill.isPaid)
                          FilledButton.tonal(
                            onPressed: () async {
                              await vm.markBillPaid(bill);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Marked "${bill.title}" paid & recorded expense',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: const Text('Mark Paid'),
                          ),
                        IconButton(
                          tooltip: 'Delete bill',
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          onPressed: () => vm.deleteBill(bill.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _GoalsTab extends StatelessWidget {
  const _GoalsTab({required this.vm});

  final PlanningViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goals = vm.goals;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Savings Goals (${goals.length})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showGoalDialog(context, vm),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New Goal'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          EmptyState(
            icon: Icons.savings_outlined,
            title: 'No savings goals yet',
            subtitle:
                'Build an emergency fund, holiday stash, or sinking fund.',
            action: FilledButton(
              onPressed: () => _showGoalDialog(context, vm),
              child: const Text('Create Goal'),
            ),
          )
        else
          ...goals.map((goal) {
            final color = Color(goal.colorValue);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ZentraCard(
                onTap: () => _showGoalDialog(context, vm, existing: goal),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            ZentraIcons.fromCode(goal.iconCode),
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                goal.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                goal.targetDate != null
                                    ? 'Target: ${ZentraFormatters.shortDate(goal.targetDate!)}'
                                    : 'Flexible target date',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        MetricPill(
                          label: '${(goal.progress * 100).toStringAsFixed(0)}%',
                          color: color,
                        ),
                        IconButton(
                          tooltip: 'Delete goal',
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          onPressed: () => vm.deleteGoal(goal.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: goal.progress,
                        minHeight: 9,
                        backgroundColor: color.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${ZentraFormatters.money(goal.currentAmount, currency: vm.currency)} / ${ZentraFormatters.compactMoney(goal.targetAmount, currency: vm.currency)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _showTopUpGoalDialog(context, vm, goal),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Top Up'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _WalletsTab extends StatelessWidget {
  const _WalletsTab({required this.vm});

  final PlanningViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallets = vm.wallets;
    final total = wallets.fold(0.0, (sum, w) => sum + w.balance);

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        ZentraCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Combined Wallet Balance',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ZentraFormatters.money(total, currency: vm.currency),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showWalletDialog(context, vm),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Wallet'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...wallets.map((w) {
          final color = Color(w.colorValue);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZentraCard(
              onTap: () => _showWalletDialog(context, vm, existing: w),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      ZentraIcons.fromCode(w.iconCode),
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              w.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (w.isDefault) ...[
                              const SizedBox(width: 8),
                              MetricPill(label: 'Default', color: color),
                            ],
                          ],
                        ),
                        Text(
                          '${w.type.label}${w.accountNumberHint != null ? ' • ${w.accountNumberHint}' : ''}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    ZentraFormatters.money(w.balance, currency: w.currency),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

Future<void> _showBudgetDialog(
  BuildContext context,
  PlanningViewModel vm, {
  Budget? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final limitCtrl = TextEditingController(
    text: existing != null ? existing.limitAmount.toStringAsFixed(0) : '',
  );
  String? categoryId = existing?.categoryId;
  final expenseCats =
      vm.categories.where((c) => c.kind == CategoryKind.expense).toList();

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New Monthly Budget' : 'Edit Budget',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: categoryId,
          decoration: const InputDecoration(labelText: 'Scope'),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('All Monthly Expenses (Overall Cap)'),
            ),
            ...expenseCats.map(
              (c) => DropdownMenuItem<String?>(
                value: c.id,
                child: Text(c.name, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (val) {
            setState(() {
              categoryId = val;
              if (nameCtrl.text.trim().isEmpty) {
                nameCtrl.text = val == null
                    ? 'Monthly Spending Cap'
                    : expenseCats.firstWhere((c) => c.id == val).name;
              }
            });
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Budget Name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: limitCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Monthly Limit (${vm.currency})',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final limit = double.tryParse(limitCtrl.text.trim());
              if (limit == null || limit <= 0) return;
              final name = nameCtrl.text.trim().isEmpty
                  ? (categoryId == null
                      ? 'Monthly Spending Cap'
                      : expenseCats
                          .firstWhere((c) => c.id == categoryId)
                          .name)
                  : nameCtrl.text.trim();
              await vm.saveBudget(
                Budget(
                  id: existing?.id ?? IdGenerator.next('bgt'),
                  categoryId: categoryId,
                  name: name,
                  limitAmount: limit,
                  year: existing?.year ?? vm.selectedYear,
                  month: existing?.month ?? vm.selectedMonth,
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Budget'),
          ),
        ),
      ],
    ),
  );
}

Future<void> _showBillDialog(
  BuildContext context,
  PlanningViewModel vm, {
  BillReminder? existing,
}) async {
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final amountCtrl = TextEditingController(
    text: existing != null ? existing.amount.toStringAsFixed(0) : '',
  );
  final accountCtrl =
      TextEditingController(text: existing?.paybillOrAccount ?? '');
  final expenseCats =
      vm.categories.where((c) => c.kind == CategoryKind.expense).toList();
  String categoryId = existing?.categoryId ??
      (expenseCats.isNotEmpty ? expenseCats.first.id : 'cat_utilities');
  String walletId = existing?.walletId ??
      (vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_mpesa');
  BillFrequency freq = existing?.frequency ?? BillFrequency.monthly;
  DateTime dueDate =
      existing?.dueDate ?? DateTime.now().add(const Duration(days: 3));

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New Bill Reminder' : 'Edit Bill',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Bill Title',
            hintText: 'e.g. KPLC Tokens, Rent, Zuku',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: 'Amount (${vm.currency})'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<BillFrequency>(
          isExpanded: true,
          initialValue: freq,
          decoration: const InputDecoration(labelText: 'Frequency'),
          items: BillFrequency.values
              .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => freq = v);
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: categoryId,
          decoration: const InputDecoration(labelText: 'Category'),
          items: expenseCats
              .map((c) => DropdownMenuItem(
                    value: c.id,
                    child: Text(c.name, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => categoryId = v);
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: walletId,
          decoration: const InputDecoration(labelText: 'Pay From Wallet'),
          items: vm.wallets
              .map((w) => DropdownMenuItem(
                    value: w.id,
                    child: Text(w.name, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => walletId = v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: accountCtrl,
          decoration: const InputDecoration(
            labelText: 'Paybill / Meter / Account (optional)',
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: dueDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked != null) setState(() => dueDate = picked);
            },
            icon: const Icon(Icons.event_rounded, size: 17),
            label: Text('Due: ${ZentraFormatters.shortDate(dueDate)}'),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final amount = double.tryParse(amountCtrl.text.trim());
              if (titleCtrl.text.trim().isEmpty ||
                  amount == null ||
                  amount <= 0) {
                return;
              }
              await vm.saveBill(
                BillReminder(
                  id: existing?.id ?? IdGenerator.next('bill'),
                  title: titleCtrl.text.trim(),
                  amount: amount,
                  categoryId: categoryId,
                  walletId: walletId,
                  dueDate: dueDate,
                  frequency: freq,
                  isPaid: existing?.isPaid ?? false,
                  lastPaidDate: existing?.lastPaidDate,
                  paybillOrAccount: accountCtrl.text.trim().isEmpty
                      ? null
                      : accountCtrl.text.trim(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Bill'),
          ),
        ),
      ],
    ),
  );
}

Future<void> _showGoalDialog(
  BuildContext context,
  PlanningViewModel vm, {
  SavingsGoal? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final targetCtrl = TextEditingController(
    text: existing != null ? existing.targetAmount.toStringAsFixed(0) : '',
  );
  final savedCtrl = TextEditingController(
    text: existing != null ? existing.currentAmount.toStringAsFixed(0) : '0',
  );
  String walletId = existing?.walletId ??
      (vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_equity');

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New Savings Goal' : 'Edit Goal',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Goal Name',
            hintText: 'e.g. Emergency Fund',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: targetCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Target Amount (${vm.currency})',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: savedCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Current Saved (${vm.currency})',
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: walletId,
          decoration: const InputDecoration(labelText: 'Linked Wallet'),
          items: vm.wallets
              .map((w) => DropdownMenuItem(
                    value: w.id,
                    child: Text(w.name, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => walletId = v);
          },
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final target = double.tryParse(targetCtrl.text.trim());
              final current = double.tryParse(savedCtrl.text.trim()) ?? 0;
              if (nameCtrl.text.trim().isEmpty ||
                  target == null ||
                  target <= 0) {
                return;
              }
              await vm.saveGoal(
                SavingsGoal(
                  id: existing?.id ?? IdGenerator.next('goal'),
                  name: nameCtrl.text.trim(),
                  targetAmount: target,
                  currentAmount: current,
                  walletId: walletId,
                  colorValue: existing?.colorValue ?? 0xFF059669,
                  iconCode:
                      existing?.iconCode ?? Icons.savings_rounded.codePoint,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Goal'),
          ),
        ),
      ],
    ),
  );
}

Future<void> _showTopUpGoalDialog(
  BuildContext context,
  PlanningViewModel vm,
  SavingsGoal goal,
) async {
  final amountCtrl = TextEditingController();
  String walletId = vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_mpesa';

  await showZentraFormSheet<void>(
    context: context,
    title: 'Top Up "${goal.name}"',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: 'Amount (${vm.currency})'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: walletId,
          decoration: const InputDecoration(labelText: 'Source Wallet'),
          items: vm.wallets
              .map((w) => DropdownMenuItem(
                    value: w.id,
                    child: Text(w.name, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => walletId = v);
          },
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amountCtrl.text.trim());
              if (amt == null || amt <= 0) return;
              await vm.contributeToGoal(
                goal: goal,
                amount: amt,
                sourceWalletId: walletId,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Contribute'),
          ),
        ),
      ],
    ),
  );
}

Future<void> _showWalletDialog(
  BuildContext context,
  PlanningViewModel vm, {
  AccountWallet? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final balanceCtrl = TextEditingController(
    text: existing != null ? existing.balance.toStringAsFixed(0) : '0',
  );
  final hintCtrl =
      TextEditingController(text: existing?.accountNumberHint ?? '');
  WalletType type = existing?.type ?? WalletType.mobileMoney;

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New Wallet' : 'Edit Wallet',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Wallet Name'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<WalletType>(
          isExpanded: true,
          initialValue: type,
          decoration: const InputDecoration(labelText: 'Type'),
          items: WalletType.values
              .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => type = v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: balanceCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Current Balance (${vm.currency})',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: hintCtrl,
          decoration: const InputDecoration(
            labelText: 'Account Hint (optional)',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final bal = double.tryParse(balanceCtrl.text.trim()) ?? 0;
              if (nameCtrl.text.trim().isEmpty) return;
              await vm.saveWallet(
                AccountWallet(
                  id: existing?.id ?? IdGenerator.next('wallet'),
                  name: nameCtrl.text.trim(),
                  type: type,
                  balance: bal,
                  currency: vm.currency,
                  colorValue: existing?.colorValue ?? 0xFF0D9488,
                  iconCode: existing?.iconCode ??
                      Icons.account_balance_wallet_rounded.codePoint,
                  accountNumberHint: hintCtrl.text.trim().isEmpty
                      ? null
                      : hintCtrl.text.trim(),
                  isDefault: existing?.isDefault ?? false,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Wallet'),
          ),
        ),
      ],
    ),
  );
}
