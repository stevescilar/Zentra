import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../domain/id_generator.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/transaction_item.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/widgets/zentra_segmented_tabs.dart';

Future<TransactionItem?> showAddTransactionSheet({
  required BuildContext context,
  required List<AccountWallet> wallets,
  required List<FinanceCategory> categories,
  required String currency,
  TransactionItem? existing,
  TransactionType initialType = TransactionType.expense,
}) {
  return showModalBottomSheet<TransactionItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _AddTransactionSheetBody(
      wallets: wallets,
      categories: categories,
      currency: currency,
      existing: existing,
      initialType: initialType,
    ),
  );
}

class _AddTransactionSheetBody extends StatefulWidget {
  const _AddTransactionSheetBody({
    required this.wallets,
    required this.categories,
    required this.currency,
    this.existing,
    required this.initialType,
  });

  final List<AccountWallet> wallets;
  final List<FinanceCategory> categories;
  final String currency;
  final TransactionItem? existing;
  final TransactionType initialType;

  @override
  State<_AddTransactionSheetBody> createState() =>
      _AddTransactionSheetBodyState();
}

class _AddTransactionSheetBodyState extends State<_AddTransactionSheetBody> {
  final _formKey = GlobalKey<FormState>();
  late TransactionType _type;
  late TextEditingController _titleController;
  late TextEditingController _amountController;
  late TextEditingController _feeController;
  late TextEditingController _noteController;
  late String _walletId;
  String? _targetWalletId;
  late String _categoryId;
  late DateTime _date;
  bool _isMinorIncome = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType;
    _titleController = TextEditingController(text: e?.title ?? '');
    _amountController = TextEditingController(
      text: e != null ? e.amount.toStringAsFixed(0) : '',
    );
    _feeController = TextEditingController(
      text: (e != null && e.fee > 0) ? e.fee.toStringAsFixed(0) : '',
    );
    _noteController = TextEditingController(text: e?.note ?? '');
    _walletId = e?.walletId ??
        (widget.wallets.isNotEmpty ? widget.wallets.first.id : 'wallet_mpesa');
    _targetWalletId = e?.targetWalletId ??
        (widget.wallets.length > 1 ? widget.wallets[1].id : null);
    _date = e?.date ?? DateTime.now();
    _isMinorIncome = e?.isMinorIncome ?? false;
    _categoryId = e?.categoryId ?? _defaultCategoryFor(_type);
  }

  String _defaultCategoryFor(TransactionType type) {
    final targetKind = type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final matching =
        widget.categories.where((c) => c.kind == targetKind).toList();
    if (matching.isNotEmpty) return matching.first.id;
    return widget.categories.isNotEmpty ? widget.categories.first.id : 'cat_fees';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _feeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final visibleCategories =
        widget.categories.where((c) => c.kind == kind).toList();
    if (visibleCategories.isNotEmpty &&
        !visibleCategories.any((c) => c.id == _categoryId)) {
      _categoryId = visibleCategories.first.id;
    }

    final formChild = RepaintBoundary(
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.existing == null ? 'New Transaction' : 'Edit Transaction',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              ZentraSegmentedTabs<TransactionType>(
                options: const [
                  ZentraTabOption(
                    value: TransactionType.expense,
                    label: 'Expense',
                  ),
                  ZentraTabOption(
                    value: TransactionType.income,
                    label: 'Income',
                  ),
                  ZentraTabOption(
                    value: TransactionType.transfer,
                    label: 'Transfer',
                  ),
                ],
                selected: _type,
                onChanged: (nextType) {
                  setState(() {
                    _type = nextType;
                    _categoryId = _defaultCategoryFor(_type);
                  });
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Amount (${widget.currency})',
                        prefixText: '${widget.currency} ',
                      ),
                      validator: (val) {
                        final parsed = double.tryParse(val?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid amount';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _feeController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Fee (opt)',
                        hintText: '0',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _type == TransactionType.transfer
                      ? 'Transfer Description'
                      : 'Title / Merchant',
                  hintText: _type == TransactionType.expense
                      ? 'e.g. Naivas Supermarket'
                      : 'e.g. Freelance Payout',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Enter a title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: widget.wallets.any((w) => w.id == _walletId)
                          ? _walletId
                          : null,
                      decoration: InputDecoration(
                        labelText: _type == TransactionType.transfer
                            ? 'From Wallet'
                            : 'Wallet',
                      ),
                      items: widget.wallets
                          .map((w) => DropdownMenuItem(
                                value: w.id,
                                child: Text(
                                  w.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _walletId = val);
                      },
                    ),
                  ),
                  if (_type == TransactionType.transfer) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: widget.wallets
                                .any((w) => w.id == _targetWalletId && w.id != _walletId)
                            ? _targetWalletId
                            : widget.wallets
                                .where((w) => w.id != _walletId)
                                .firstOrNull
                                ?.id,
                        decoration: const InputDecoration(
                          labelText: 'To Wallet',
                        ),
                        items: widget.wallets
                            .where((w) => w.id != _walletId)
                            .map((w) => DropdownMenuItem(
                                  value: w.id,
                                  child: Text(
                                    w.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _targetWalletId = val),
                      ),
                    ),
                  ],
                ],
              ),
              if (_type != TransactionType.transfer) ...[
                const SizedBox(height: 14),
                Text(
                  'Category',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: visibleCategories.map((cat) {
                    final selected = cat.id == _categoryId;
                    final color = Color(cat.colorValue);
                    return ChoiceChip(
                      selected: selected,
                      showCheckmark: false,
                      label: Text(cat.name),
                      avatar: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: selected
                              ? theme.colorScheme.onPrimary
                              : color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      selectedColor: theme.colorScheme.primary,
                      labelStyle: TextStyle(
                        color: selected ? theme.colorScheme.onPrimary : null,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) => setState(() => _categoryId = cat.id),
                    );
                  }).toList(),
                ),
              ],
              if (_type == TransactionType.income) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mark as Minor / Side Income'),
                  subtitle: const Text(
                    'Track small inflows separately from primary salary',
                  ),
                  value: _isMinorIncome,
                  onChanged: (v) => setState(() => _isMinorIncome = v),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setState(() {
                            _date = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              _date.hour,
                              _date.minute,
                            );
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(DateFormat('EEE, MMM d, yyyy').format(_date)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Add receipt reference or details',
                ),
              ),
              if (widget.existing?.rawSms != null &&
                  widget.existing!.rawSms!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.sms_outlined,
                            size: 15,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Original SMS Receipt',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (widget.existing?.referenceCode != null) ...[
                            const Spacer(),
                            Text(
                              widget.existing!.referenceCode!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        widget.existing!.rawSms!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _type == TransactionType.expense
                        ? ZentraColors.expense
                        : theme.colorScheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _submit,
                  child: Text(
                    widget.existing == null ? 'Save Transaction' : 'Update Transaction',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return _KeyboardInsetPadding(child: formChild);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.parse(_amountController.text.trim());
    final fee = double.tryParse(_feeController.text.trim()) ?? 0.0;
    final existing = widget.existing;

    final item = TransactionItem(
      id: existing?.id ?? IdGenerator.next('tx'),
      title: _titleController.text.trim(),
      amount: amount,
      fee: fee,
      type: _type,
      categoryId: _type == TransactionType.transfer ? 'cat_fees' : _categoryId,
      walletId: _walletId,
      targetWalletId: _type == TransactionType.transfer ? _targetWalletId : null,
      date: _date,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      merchant: existing?.merchant ?? _titleController.text.trim(),
      referenceCode: existing?.referenceCode,
      rawSms: existing?.rawSms,
      source: existing?.source ?? TransactionSource.manual,
      isMinorIncome: _type == TransactionType.income && _isMinorIncome,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    Navigator.of(context).pop(item);
  }
}

class _KeyboardInsetPadding extends StatelessWidget {
  const _KeyboardInsetPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: child,
    );
  }
}
