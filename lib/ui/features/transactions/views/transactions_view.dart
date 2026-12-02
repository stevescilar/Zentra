import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../domain/models/transaction_item.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/pdf_export_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/zentra_card.dart';
import '../view_models/transactions_view_model.dart';
import 'add_transaction_sheet.dart';

class TransactionsView extends StatefulWidget {
  const TransactionsView({super.key, required this.viewModel});

  final TransactionsViewModel viewModel;

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.viewModel.searchQuery);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _dateGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return DateFormat('EEEE').format(date);
    return DateFormat('MMMM yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            tooltip: 'Export Filtered PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final res = await viewModel.exportFilteredPdf();
              if (context.mounted) {
                await showPdfExportResultDialog(
                  context: context,
                  result: res,
                  onShare: viewModel.sharePdf,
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
              // Kept outside ListenableBuilder so typing does not rebuild TextField.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchCtrl,
                  builder: (context, value, _) {
                    return TextField(
                      controller: _searchCtrl,
                      onChanged: viewModel.setSearchQuery,
                      decoration: InputDecoration(
                        hintText: 'Search merchant, category, or M-Pesa ref...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: value.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  viewModel.setSearchQuery('');
                                },
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: viewModel,
                  builder: (context, _) {
                    final txs = viewModel.filteredTransactions;
                    final cats = viewModel.categoriesById;
                    final wallets = viewModel.walletsById;
                    final selectedCategory = viewModel.categoryIdFilter != null
                        ? cats[viewModel.categoryIdFilter!]
                        : null;

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: Column(
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    FilterChip(
                                      label: const Text('All'),
                                      selected: viewModel.typeFilter == null &&
                                          !viewModel.smsOnly &&
                                          viewModel.categoryIdFilter == null &&
                                          viewModel.walletIdFilter == null,
                                      onSelected: (_) {
                                        _searchCtrl.clear();
                                        viewModel.clearFilters();
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    if (selectedCategory != null) ...[
                                      InputChip(
                                        label: Text(selectedCategory.name),
                                        selected: true,
                                        onDeleted: () =>
                                            viewModel.setCategoryFilter(null),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    FilterChip(
                                      label: const Text('Expenses'),
                                      selected: viewModel.typeFilter ==
                                          TransactionType.expense,
                                      onSelected: (sel) =>
                                          viewModel.setTypeFilter(
                                        sel ? TransactionType.expense : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilterChip(
                                      label: const Text('Income'),
                                      selected: viewModel.typeFilter ==
                                          TransactionType.income,
                                      onSelected: (sel) =>
                                          viewModel.setTypeFilter(
                                        sel ? TransactionType.income : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilterChip(
                                      label: const Text('SMS Tracked'),
                                      avatar: const Icon(
                                        Icons.sms_rounded,
                                        size: 16,
                                      ),
                                      selected: viewModel.smsOnly,
                                      onSelected: viewModel.toggleSmsOnly,
                                    ),
                                    const SizedBox(width: 8),
                                    ...viewModel.wallets.map((w) {
                                      final selected =
                                          viewModel.walletIdFilter == w.id;
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8),
                                        child: FilterChip(
                                          label: Text(w.name),
                                          selected: selected,
                                          onSelected: (sel) =>
                                              viewModel.setWalletFilter(
                                            sel ? w.id : null,
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              ZentraCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${txs.length} transactions',
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Out: ${ZentraFormatters.compactMoney(viewModel.filteredExpenseTotal, currency: viewModel.currency)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        color: ZentraColors.expense,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      'In: ${ZentraFormatters.compactMoney(viewModel.filteredIncomeTotal, currency: viewModel.currency)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        color: ZentraColors.income,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: () async {
                              final summary = await viewModel.pullToSync();
                              if (context.mounted && summary.matchedCount > 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Synced ${summary.matchedCount} SMS alert(s)',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: txs.isEmpty
                                ? ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children: [
                                      EmptyState(
                                        icon: Icons.receipt_long_rounded,
                                        title: 'No matching transactions',
                                        subtitle:
                                            'Add an expense or income manually, or pull down to sync your M-Pesa / Bank SMS alerts.',
                                        action: FilledButton.icon(
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            viewModel.clearFilters();
                                          },
                                          icon:
                                              const Icon(Icons.refresh_rounded),
                                          label: const Text('Reset Filters'),
                                        ),
                                      ),
                                    ],
                                  )
                                : ListView.builder(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      100,
                                    ),
                                    itemCount: txs.length,
                                    itemBuilder: (context, index) {
                                      final tx = txs[index];
                                      final label = _dateGroupLabel(tx.date);
                                      final showHeader = index == 0 ||
                                          _dateGroupLabel(
                                                  txs[index - 1].date) !=
                                              label;
                                      final cat = cats[tx.categoryId];
                                      final wallet = wallets[tx.walletId];
                                      final isExpense =
                                          tx.type == TransactionType.expense;
                                      final isIncome =
                                          tx.type == TransactionType.income;
                                      final amountColor = isIncome
                                          ? ZentraColors.income
                                          : theme.colorScheme.onSurface;
                                      final isSms = tx.source ==
                                              TransactionSource.smsAuto ||
                                          tx.source ==
                                              TransactionSource.smsReview;
                                      final metaParts = <String>[
                                        cat?.name ?? 'General',
                                        wallet?.name ?? 'Wallet',
                                        ZentraFormatters.relativeDate(tx.date),
                                        if (isSms) 'SMS',
                                        if (tx.referenceCode != null)
                                          tx.referenceCode!,
                                      ];

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (showHeader)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                top: index == 0 ? 2 : 12,
                                                bottom: 8,
                                                left: 2,
                                              ),
                                              child: Text(
                                                label,
                                                style: theme
                                                    .textTheme.labelLarge
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            child: Dismissible(
                                              key: ValueKey(tx.id),
                                              direction:
                                                  DismissDirection.endToStart,
                                              background: Container(
                                                alignment:
                                                    Alignment.centerRight,
                                                padding: const EdgeInsets.only(
                                                  right: 20,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: ZentraColors.expense,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              onDismissed: (_) {
                                                viewModel
                                                    .deleteTransaction(tx.id);
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'Deleted "${tx.title}"',
                                                    ),
                                                  ),
                                                );
                                              },
                                              child: ZentraCard(
                                                padding:
                                                    const EdgeInsets.all(14),
                                                onTap: () async {
                                                  final edited =
                                                      await showAddTransactionSheet(
                                                    context: context,
                                                    wallets: viewModel.wallets,
                                                    categories:
                                                        viewModel.categories,
                                                    currency:
                                                        viewModel.currency,
                                                    existing: tx,
                                                  );
                                                  if (edited != null) {
                                                    await viewModel
                                                        .updateTransaction(
                                                            edited);
                                                  }
                                                },
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 38,
                                                      height: 38,
                                                      decoration: BoxDecoration(
                                                        color: theme.colorScheme
                                                            .onSurface
                                                            .withValues(
                                                                alpha: 0.05),
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: Icon(
                                                        ZentraIcons.fromCode(
                                                          cat?.iconCode ??
                                                              0xe57a,
                                                        ),
                                                        color: theme.colorScheme
                                                            .onSurfaceVariant,
                                                        size: 18,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            tx.title,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .bodyMedium
                                                                ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Text(
                                                            metaParts
                                                                .join(' · '),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: theme
                                                                .textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                              color: theme
                                                                  .colorScheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .end,
                                                      children: [
                                                        Text(
                                                          ZentraFormatters
                                                              .money(
                                                            isExpense
                                                                ? -tx
                                                                    .effectiveAmount
                                                                : tx.amount,
                                                            currency: viewModel
                                                                .currency,
                                                            signed: isIncome,
                                                          ),
                                                          style: theme.textTheme
                                                              .bodyMedium
                                                              ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: amountColor,
                                                            fontFeatures: const [
                                                              FontFeature
                                                                  .tabularFigures(),
                                                            ],
                                                          ),
                                                        ),
                                                        if (tx.fee > 0)
                                                          Text(
                                                            'incl. ${ZentraFormatters.money(tx.fee, currency: viewModel.currency)} fee',
                                                            style: theme
                                                                .textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                              color: theme
                                                                  .colorScheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
