import 'package:flutter/material.dart';

import '../../../../domain/id_generator.dart';
import '../../../../domain/models/bill_reminder.dart';
import '../../../../domain/models/loan_bill.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_pill.dart';
import '../../../core/widgets/zentra_bottom_sheet.dart';
import '../../../core/widgets/zentra_card.dart';
import '../view_models/planning_view_model.dart';

class LoansTab extends StatelessWidget {
  const LoansTab({super.key, required this.vm});

  final PlanningViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loans = vm.loans;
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
                      'Outstanding Loan Balance',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ZentraFormatters.money(
                        vm.totalRemainingLoans,
                        currency: vm.currency,
                      ),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: vm.totalRemainingLoans > 0
                            ? ZentraColors.expense
                            : ZentraColors.income,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        MetricPill(
                          label:
                              'Installments: ${ZentraFormatters.compactMoney(vm.totalMonthlyLoanInstallments, currency: vm.currency)}',
                          color: theme.colorScheme.primary,
                        ),
                        if (vm.overdueLoansCount > 0)
                          MetricPill(
                            label: '${vm.overdueLoansCount} overdue',
                            color: ZentraColors.expense,
                            icon: Icons.warning_amber_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showLoanDialog(context, vm),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Loan'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (loans.isEmpty)
          EmptyState(
            icon: Icons.request_quote_rounded,
            title: 'No loans tracked',
            subtitle:
                'Track SACCO, M-Shwari, KCB M-Pesa, Fuliza, HELB, or bank loan installments & remaining balances.',
            action: FilledButton(
              onPressed: () => _showLoanDialog(context, vm),
              child: const Text('Add Loan Bill'),
            ),
          )
        else
          ...loans.map((loan) {
            final wallet = wallets[loan.walletId];
            final badgeColor = loan.isSettled
                ? ZentraColors.income
                : (loan.isOverdue
                    ? ZentraColors.expense
                    : (loan.isDueSoon
                        ? ZentraColors.warning
                        : theme.colorScheme.primary));

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ZentraCard(
                onTap: () => _showLoanDialog(context, vm, existing: loan),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.request_quote_rounded,
                            color: badgeColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loan.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${loan.lender.isNotEmpty ? '${loan.lender} • ' : ''}${loan.frequency.label} • ${wallet?.name ?? 'Wallet'}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              ZentraFormatters.money(
                                loan.remainingBalance,
                                currency: vm.currency,
                              ),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: loan.isSettled
                                    ? ZentraColors.income
                                    : ZentraColors.expense,
                              ),
                            ),
                            Text(
                              'left of ${ZentraFormatters.compactMoney(loan.principalAmount, currency: vm.currency)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: loan.progress,
                        minHeight: 8,
                        backgroundColor: badgeColor.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(badgeColor),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        MetricPill(
                          label: ZentraFormatters.dueLabel(
                            loan.daysUntilDue,
                            loan.isSettled,
                          ),
                          color: badgeColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Installment: ${ZentraFormatters.compactMoney(loan.installmentAmount, currency: vm.currency)}${loan.interestRate > 0 ? ' • ${loan.interestRate.toStringAsFixed(1)}%' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (!loan.isSettled)
                          FilledButton.tonal(
                            onPressed: () =>
                                _showPayLoanDialog(context, vm, loan),
                            child: const Text('Pay'),
                          ),
                        IconButton(
                          tooltip: 'Delete loan',
                          icon:
                              const Icon(Icons.delete_outline_rounded, size: 19),
                          onPressed: () => vm.deleteLoan(loan.id),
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

Future<void> _showLoanDialog(
  BuildContext context,
  PlanningViewModel vm, {
  LoanBill? existing,
}) async {
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final lenderCtrl = TextEditingController(text: existing?.lender ?? '');
  final principalCtrl = TextEditingController(
    text: existing != null ? existing.principalAmount.toStringAsFixed(0) : '',
  );
  final remainingCtrl = TextEditingController(
    text: existing != null ? existing.remainingBalance.toStringAsFixed(0) : '',
  );
  final installmentCtrl = TextEditingController(
    text: existing != null ? existing.installmentAmount.toStringAsFixed(0) : '',
  );
  final rateCtrl = TextEditingController(
    text: existing != null && existing.interestRate > 0
        ? existing.interestRate.toStringAsFixed(1)
        : '',
  );
  String walletId = existing?.walletId ??
      (vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_mpesa');
  BillFrequency freq = existing?.frequency ?? BillFrequency.monthly;
  DateTime dueDate =
      existing?.nextDueDate ?? DateTime.now().add(const Duration(days: 7));

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New Loan Bill' : 'Edit Loan Bill',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Loan Name',
            hintText: 'e.g. KCB M-Pesa, SACCO Loan, HELB',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: lenderCtrl,
          decoration: const InputDecoration(
            labelText: 'Lender (optional)',
            hintText: 'e.g. KCB, Stima SACCO, M-Shwari',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: principalCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Original / Total Loan (${vm.currency})',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: remainingCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Remaining Balance (${vm.currency})',
            hintText: 'Leave blank if same as total',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: installmentCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Installment (${vm.currency})',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: rateCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Rate %',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<BillFrequency>(
          isExpanded: true,
          initialValue: freq,
          decoration: const InputDecoration(labelText: 'Schedule'),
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
            label: Text('Next Due: ${ZentraFormatters.shortDate(dueDate)}'),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: () async {
              final principal = double.tryParse(principalCtrl.text.trim());
              final installment = double.tryParse(installmentCtrl.text.trim());
              if (titleCtrl.text.trim().isEmpty ||
                  principal == null ||
                  principal <= 0 ||
                  installment == null ||
                  installment <= 0) {
                return;
              }
              final remaining =
                  double.tryParse(remainingCtrl.text.trim()) ?? principal;
              final rate = double.tryParse(rateCtrl.text.trim()) ?? 0.0;

              await vm.saveLoan(
                LoanBill(
                  id: existing?.id ?? IdGenerator.next('loan'),
                  title: titleCtrl.text.trim(),
                  lender: lenderCtrl.text.trim(),
                  principalAmount: principal,
                  remainingBalance: remaining.clamp(0.0, double.infinity),
                  installmentAmount: installment,
                  interestRate: rate,
                  nextDueDate: dueDate,
                  frequency: freq,
                  walletId: walletId,
                  categoryId: existing?.categoryId ?? 'cat_loans',
                  isSettled: remaining <= 0,
                  lastPaidDate: existing?.lastPaidDate,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save Loan'),
          ),
        ),
      ],
    ),
  );
}

Future<void> _showPayLoanDialog(
  BuildContext context,
  PlanningViewModel vm,
  LoanBill loan,
) async {
  final defaultPay = loan.installmentAmount > loan.remainingBalance
      ? loan.remainingBalance
      : loan.installmentAmount;
  final amountCtrl = TextEditingController(text: defaultPay.toStringAsFixed(0));
  String walletId = vm.wallets.any((w) => w.id == loan.walletId)
      ? loan.walletId
      : (vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_mpesa');

  await showZentraFormSheet<void>(
    context: context,
    title: 'Pay "${loan.title}"',
    builder: (ctx, setState) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: amountCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Payment Amount (${vm.currency})',
            helperText:
                'Remaining: ${ZentraFormatters.money(loan.remainingBalance, currency: vm.currency)}',
          ),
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
              await vm.payLoanInstallment(
                loan: loan,
                amount: amt,
                sourceWalletId: walletId,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Recorded ${ZentraFormatters.money(amt, currency: vm.currency)} loan payment',
                    ),
                  ),
                );
              }
            },
            child: const Text('Record Payment'),
          ),
        ),
      ],
    ),
  );
}
