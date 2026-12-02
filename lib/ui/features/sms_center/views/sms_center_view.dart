import 'package:flutter/material.dart';

import '../../../../domain/id_generator.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/sms_inbox_item.dart';
import '../../../../domain/models/sms_rule.dart';
import '../../../../domain/models/transaction_item.dart';
import '../../../core/theme/zentra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/metric_pill.dart';
import '../../../core/widgets/zentra_bottom_sheet.dart';
import '../../../core/widgets/zentra_card.dart';
import '../../../core/widgets/zentra_segmented_tabs.dart';
import '../view_models/sms_view_model.dart';

class SmsCenterView extends StatefulWidget {
  const SmsCenterView({super.key, required this.viewModel});

  final SmsViewModel viewModel;

  @override
  State<SmsCenterView> createState() => _SmsCenterViewState();
}

class _SmsCenterViewState extends State<SmsCenterView> {
  final _senderCtrl = TextEditingController(text: 'MPESA');
  final _bodyCtrl = TextEditingController();
  bool _showTester = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.refreshPermissionStatus();
  }

  @override
  void dispose() {
    _senderCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final theme = Theme.of(context);
        final pending = vm.pendingSms;
        final processed = vm.processedSms;

        return Scaffold(
          appBar: AppBar(
            title: const Text('SMS Auto-Tracker'),
            actions: [
              TextButton.icon(
                onPressed: () => setState(() => _showTester = !_showTester),
                icon: Icon(
                  _showTester ? Icons.expand_less_rounded : Icons.science_outlined,
                  size: 18,
                ),
                label: const Text('Test SMS'),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                children: [
                  _MonitorControlCard(vm: vm),
                  if (_showTester) ...[
                    const SizedBox(height: 12),
                    _SmsTesterCard(
                      vm: vm,
                      senderCtrl: _senderCtrl,
                      bodyCtrl: _bodyCtrl,
                    ),
                  ],
                  const SizedBox(height: 14),
                  ZentraSegmentedTabs<int>(
                    options: [
                      ZentraTabOption(
                        value: 0,
                        label: 'Review (${pending.length})',
                      ),
                      ZentraTabOption(
                        value: 1,
                        label: 'History (${processed.length})',
                      ),
                      ZentraTabOption(
                        value: 2,
                        label: 'Rules (${vm.rules.length})',
                      ),
                    ],
                    selected: vm.selectedTab,
                    onChanged: vm.setSelectedTab,
                  ),
                  const SizedBox(height: 14),
                  if (vm.selectedTab == 0)
                    _buildReviewList(context, vm, pending, theme)
                  else if (vm.selectedTab == 1)
                    _buildHistoryList(context, vm, processed, theme)
                  else
                    _buildRulesList(context, vm, theme),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReviewList(
    BuildContext context,
    SmsViewModel vm,
    List<SmsInboxItem> pending,
    ThemeData theme,
  ) {
    if (pending.isEmpty) {
      final hasHistory = vm.processedSms.isNotEmpty;
      return EmptyState(
        icon: Icons.mark_email_read_outlined,
        title: 'No SMS waiting for review',
        subtitle: vm.autoAllocateSms && hasHistory
            ? 'Auto-Allocate is ON, so matched alerts went straight to History & Ledger. Turn off Auto-Allocate above to review every SMS manually first.'
            : 'High-confidence SMS alerts are auto-allocated. Uncategorized alerts (or all alerts when Auto-Allocate is OFF) appear here.',
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            if (vm.isAndroidSupported)
              FilledButton.icon(
                onPressed: vm.isSyncing
                    ? null
                    : () async {
                        if (!vm.hasPermission) {
                          final ok = await vm.requestPermissions();
                          if (!ok) return;
                        }
                        final summary = await vm.syncAndroidInbox();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                summary.permissionDenied
                                    ? 'SMS permission is required to scan your inbox.'
                                    : 'Scanned ${summary.scannedCount} SMS • ${summary.autoAllocatedCount} auto-allocated, ${summary.pendingReviewCount} for review',
                              ),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Scan SMS Inbox'),
              ),
            if (hasHistory)
              FilledButton.tonalIcon(
                onPressed: () => vm.setSelectedTab(1),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: Text('View History (${vm.processedSms.length})'),
              ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _showTester = true),
              icon: const Icon(Icons.science_outlined, size: 18),
              label: const Text('Test with Sample SMS'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: pending
          .map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PendingSmsCard(item: item, vm: vm),
            ),
          )
          .toList(),
    );
  }

  Widget _buildHistoryList(
    BuildContext context,
    SmsViewModel vm,
    List<SmsInboxItem> processed,
    ThemeData theme,
  ) {
    if (processed.isEmpty) {
      return const EmptyState(
        icon: Icons.sms_outlined,
        title: 'No processed SMS yet',
        subtitle:
            'Sync your Android SMS inbox or test a Kenyan M-Pesa / Bank SMS alert.',
      );
    }

    return Column(
      children: processed.map((item) {
        final cat = vm.categoriesById[item.suggestedCategoryId];
        final statusColor = switch (item.status) {
          SmsAllocationStatus.autoAllocated => ZentraColors.emerald,
          SmsAllocationStatus.approved => ZentraColors.income,
          SmsAllocationStatus.ignored => theme.colorScheme.onSurfaceVariant,
          SmsAllocationStatus.pendingReview => ZentraColors.warning,
        };
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ZentraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MetricPill(label: item.status.label, color: statusColor),
                    const SizedBox(width: 8),
                    MetricPill(
                      label: item.parsedType == TransactionType.income
                          ? (item.isMinorIncome ? 'Minor Income' : 'Income')
                          : 'Expense',
                      color: item.parsedType == TransactionType.income
                          ? ZentraColors.income
                          : ZentraColors.expense,
                    ),
                    const Spacer(),
                    Text(
                      ZentraFormatters.money(
                        item.parsedAmount,
                        currency: vm.currency,
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.parsedMerchant} • ${cat?.name ?? 'General'}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (item.status == SmsAllocationStatus.autoAllocated) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.matchedRuleName != null
                            ? 'Rule: ${item.matchedRuleName}'
                            : 'Confidence: ${(item.confidence * 100).toStringAsFixed(0)}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => vm.undoAutoAllocated(item),
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: const Text('Move to Review'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRulesList(
    BuildContext context,
    SmsViewModel vm,
    ThemeData theme,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Auto-Categorization Rules',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showRuleDialog(context, vm),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Rule'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...vm.rules.map((rule) {
          final cat = vm.categoriesById[rule.categoryId];
          final wallet = vm.walletsById[rule.walletId];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZentraCard(
              onTap: () => _showRuleDialog(context, vm, existing: rule),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rule.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Contains "${rule.bodyKeyword}"${rule.senderPattern.isNotEmpty ? ' • From ${rule.senderPattern}' : ''}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (rule.isLearned)
                              const MetricPill(
                                label: 'Learned',
                                color: ZentraColors.indigo,
                                icon: Icons.auto_awesome_rounded,
                              ),
                            MetricPill(
                              label: rule.matchType.label,
                              color: rule.matchType == TransactionType.income
                                  ? ZentraColors.income
                                  : ZentraColors.expense,
                            ),
                            MetricPill(
                              label: cat?.name ?? 'Category',
                              color: Color(cat?.colorValue ?? 0xFF0D9488),
                            ),
                            if (wallet != null)
                              MetricPill(
                                label: wallet.name,
                                color: Color(wallet.colorValue),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: rule.isEnabled,
                    onChanged: (v) => vm.saveRule(rule.copyWith(isEnabled: v)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                    onPressed: () => vm.deleteRule(rule.id),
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

class _MonitorControlCard extends StatelessWidget {
  const _MonitorControlCard({required this.vm});

  final SmsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZentraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.sms_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'M-Pesa & Bank SMS Engine',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      vm.isAndroidSupported
                          ? (vm.hasPermission
                              ? 'Android SMS permission active'
                              : 'Grant SMS permission to monitor & sync inbox')
                          : 'Desktop/Test Mode • Paste or simulate SMS below',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Monitor Incoming SMS'),
            subtitle: const Text(
              'Auto-detects debits/expenses and minor income alerts',
            ),
            value: vm.smsMonitorEnabled,
            onChanged: vm.setSmsMonitorEnabled,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-Allocate High-Confidence SMS'),
            subtitle: const Text(
              'Matches rules & merchants automatically; uncertain items go to Review',
            ),
            value: vm.autoAllocateSms,
            onChanged: vm.setAutoAllocateSms,
          ),
          if (vm.isAndroidSupported) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (!vm.hasPermission)
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await vm.requestPermissions();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'SMS permissions granted! Monitoring active.'
                                  : 'SMS permission denied. You can still paste SMS alerts.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.verified_user_outlined, size: 18),
                    label: const Text('Enable SMS Access'),
                  ),
                FilledButton.tonalIcon(
                  onPressed: vm.isSyncing
                      ? null
                      : () async {
                          if (!vm.hasPermission) {
                            final ok = await vm.requestPermissions();
                            if (!ok) return;
                          }
                          final summary = await vm.syncAndroidInbox();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  summary.permissionDenied
                                      ? 'SMS permission denied. Please grant SMS access.'
                                      : 'Scanned ${summary.scannedCount} SMS • ${summary.autoAllocatedCount} auto-allocated, ${summary.pendingReviewCount} for review',
                                ),
                              ),
                            );
                          }
                        },
                  icon: vm.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 18),
                  label: Text(vm.isSyncing ? 'Syncing...' : 'Scan SMS Inbox'),
                ),
                OutlinedButton.icon(
                  onPressed: vm.isSyncing
                      ? null
                      : () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Clear Data & Rescan SMS?'),
                              content: const Text(
                                'This clears existing transactions, budgets, bills, and SMS history, resets wallet balances to 0, and scans your last 90 days of SMS.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Clear & Scan'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          if (!vm.hasPermission) {
                            final ok = await vm.requestPermissions();
                            if (!ok) return;
                          }
                          final summary = await vm.clearDataAndScanSms();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Cleared & scanned ${summary.scannedCount} SMS • ${summary.autoAllocatedCount} auto-allocated, ${summary.pendingReviewCount} for review',
                                ),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Clear & Rescan'),
                ),
              ],
            ),
            if (vm.lastSyncSummary != null) ...[
              const SizedBox(height: 10),
              Text(
                vm.lastSyncSummary!.permissionDenied
                    ? 'Last scan blocked: SMS permission not granted.'
                    : 'Last scan: ${vm.lastSyncSummary!.scannedCount} SMS checked • ${vm.lastSyncSummary!.matchedCount} matched (${vm.lastSyncSummary!.autoAllocatedCount} auto-allocated, ${vm.lastSyncSummary!.pendingReviewCount} in Review)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SmsTesterCard extends StatelessWidget {
  const _SmsTesterCard({
    required this.vm,
    required this.senderCtrl,
    required this.bodyCtrl,
  });

  final SmsViewModel vm;
  final TextEditingController senderCtrl;
  final TextEditingController bodyCtrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ZentraCard(
      borderColor: theme.colorScheme.primary.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SMS Simulator & Paste Tester',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: const Text('M-Pesa KPLC'),
                onPressed: () {
                  senderCtrl.text = 'MPESA';
                  bodyCtrl.text =
                      'UK82L9P1QM Confirmed. Ksh1,850.00 sent to KPLC PREPAID for account 37109281722 on 01/12/26 at 2:10 PM. New M-PESA balance is Ksh26,577.00. Transaction cost, Ksh23.00.';
                },
              ),
              ActionChip(
                label: const Text('Naivas Till'),
                onPressed: () {
                  senderCtrl.text = 'MPESA';
                  bodyCtrl.text =
                      'UK82M4Z7TR Confirmed. Ksh2,430.00 paid to NAIVAS SUPERMARKET. on 01/12/26 at 3:05 PM. New M-PESA balance is Ksh24,147.00. Transaction cost, Ksh0.00.';
                },
              ),
              ActionChip(
                label: const Text('M-Pesa In (Minor)'),
                onPressed: () {
                  senderCtrl.text = 'MPESA';
                  bodyCtrl.text =
                      'UK82Q1W5BN Confirmed. You have received Ksh3,200.00 from JANE WANJIKU 0722110099 on 01/12/26 at 4:15 PM. New M-PESA balance is Ksh27,347.00.';
                },
              ),
              ActionChip(
                label: const Text('Equity POS'),
                onPressed: () {
                  senderCtrl.text = 'EQUITY';
                  bodyCtrl.text =
                      'Confirmed. KES 1,950.00 debited from Acc 4821 for POS purchase at TOTALENERGIES KILIMANI. Ref EQ771294. Avail Bal KES 138,500.00.';
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: senderCtrl,
            decoration: const InputDecoration(labelText: 'Sender ID'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: bodyCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Paste transaction SMS body',
              hintText: 'Paste an M-Pesa or bank alert SMS...',
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () async {
                if (bodyCtrl.text.trim().isEmpty) return;
                final res = await vm.testOrIngestRawSms(
                  sender: senderCtrl.text,
                  body: bodyCtrl.text,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res == null
                            ? 'SMS ignored (not recognized as a transaction alert).'
                            : res.status == SmsAllocationStatus.autoAllocated
                                ? 'Auto-allocated ${ZentraFormatters.money(res.parsedAmount, currency: vm.currency)} (${res.parsedType.label})!'
                                : 'Queued "${res.parsedMerchant}" for review.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
              label: const Text('Parse & Allocate'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingSmsCard extends StatefulWidget {
  const _PendingSmsCard({required this.item, required this.vm});

  final SmsInboxItem item;
  final SmsViewModel vm;

  @override
  State<_PendingSmsCard> createState() => _PendingSmsCardState();
}

class _PendingSmsCardState extends State<_PendingSmsCard> {
  late TransactionType _type;
  late String _categoryId;
  late String _walletId;
  late bool _learnRule;
  late TextEditingController _keywordCtrl;

  @override
  void initState() {
    super.initState();
    _type = widget.item.parsedType;
    _categoryId = widget.item.suggestedCategoryId;
    _walletId = widget.item.suggestedWalletId;
    final suggested = widget.vm.suggestRuleKeyword(widget.item);
    _learnRule = suggested != null;
    _keywordCtrl = TextEditingController(text: suggested ?? '');
  }

  @override
  void dispose() {
    _keywordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final vm = widget.vm;
    final targetKind = _type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final cats = vm.categories.where((c) => c.kind == targetKind).toList();
    if (cats.isNotEmpty && !cats.any((c) => c.id == _categoryId)) {
      _categoryId = cats.first.id;
    }

    return ZentraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MetricPill(label: item.sender, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              MetricPill(
                label: '${(item.confidence * 100).toStringAsFixed(0)}% match',
                color: ZentraColors.warning,
              ),
              const Spacer(),
              Text(
                ZentraFormatters.money(item.parsedAmount, currency: vm.currency),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _type == TransactionType.income
                      ? ZentraColors.income
                      : ZentraColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.parsedMerchant,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.body,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<TransactionType>(
                  isExpanded: true,
                  initialValue: _type,
                  decoration: const InputDecoration(
                    labelText: 'Allocate As',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: TransactionType.expense,
                      child: Text('Expense', overflow: TextOverflow.ellipsis),
                    ),
                    DropdownMenuItem(
                      value: TransactionType.income,
                      child: Text('Income', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _type = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: cats.any((c) => c.id == _categoryId)
                      ? _categoryId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    isDense: true,
                  ),
                  items: cats
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              c.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _categoryId = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: vm.wallets.any((w) => w.id == _walletId)
                ? _walletId
                : null,
            decoration: const InputDecoration(
              labelText: 'Wallet',
              isDense: true,
            ),
            items: vm.wallets
                .map((w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(w.name, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _walletId = v);
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Auto-allocate similar SMS next time',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            subtitle: const Text(
              'Learns a rule from this review for future matching SMS',
              style: TextStyle(fontSize: 12),
            ),
            value: _learnRule,
            onChanged: (v) => setState(() => _learnRule = v),
          ),
          if (_learnRule) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _keywordCtrl,
              decoration: const InputDecoration(
                labelText: 'Match keyword in SMS',
                hintText: 'e.g. ARTCAFFE or NAIVAS',
                isDense: true,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => vm.ignoreSms(item.id),
                child: const Text('Ignore'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () async {
                  final learned = await vm.approveSms(
                    item,
                    type: _type,
                    categoryId: _categoryId,
                    walletId: _walletId,
                    learnRule: _learnRule,
                    customRuleKeyword: _keywordCtrl.text,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          learned != null
                              ? 'Approved & learned rule "${learned.bodyKeyword}" for future SMS!'
                              : 'SMS approved and recorded.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Approve & Record'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showRuleDialog(
  BuildContext context,
  SmsViewModel vm, {
  SmsRule? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final senderCtrl = TextEditingController(text: existing?.senderPattern ?? '');
  final keywordCtrl = TextEditingController(text: existing?.bodyKeyword ?? '');
  TransactionType type = existing?.matchType ?? TransactionType.expense;
  String categoryId = existing?.categoryId ??
      (vm.categories.isNotEmpty ? vm.categories.first.id : 'cat_groceries');
  String walletId = existing?.walletId ??
      (vm.wallets.isNotEmpty ? vm.wallets.first.id : 'wallet_mpesa');
  bool autoApprove = existing?.autoApprove ?? true;

  await showZentraFormSheet<void>(
    context: context,
    title: existing == null ? 'New SMS Rule' : 'Edit SMS Rule',
    builder: (ctx, setState) {
      final targetKind = type == TransactionType.income
          ? CategoryKind.income
          : CategoryKind.expense;
      final cats = vm.categories.where((c) => c.kind == targetKind).toList();
      if (cats.isNotEmpty && !cats.any((c) => c.id == categoryId)) {
        categoryId = cats.first.id;
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Rule Name',
              hintText: 'e.g. Carrefour Groceries',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: keywordCtrl,
            decoration: const InputDecoration(
              labelText: 'SMS Body Contains Keyword',
              hintText: 'e.g. CARREFOUR or KPLC',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: senderCtrl,
            decoration: const InputDecoration(
              labelText: 'Sender Filter (optional)',
              hintText: 'e.g. MPESA, EQUITY',
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<TransactionType>(
            isExpanded: true,
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Transaction Type'),
            items: const [
              DropdownMenuItem(
                value: TransactionType.expense,
                child: Text('Expense'),
              ),
              DropdownMenuItem(
                value: TransactionType.income,
                child: Text('Income (Minor)'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => type = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: categoryId,
            decoration: const InputDecoration(labelText: 'Category'),
            items: cats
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
            decoration: const InputDecoration(labelText: 'Wallet'),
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
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-allocate immediately'),
            value: autoApprove,
            onChanged: (v) => setState(() => autoApprove = v),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    keywordCtrl.text.trim().isEmpty) {
                  return;
                }
                await vm.saveRule(
                  SmsRule(
                    id: existing?.id ?? IdGenerator.next('rule'),
                    name: nameCtrl.text.trim(),
                    senderPattern: senderCtrl.text.trim(),
                    bodyKeyword: keywordCtrl.text.trim(),
                    matchType: type,
                    categoryId: categoryId,
                    walletId: walletId,
                    autoApprove: autoApprove,
                    priority: existing?.priority ?? 5,
                    isEnabled: existing?.isEnabled ?? true,
                    isLearned: existing?.isLearned ?? false,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Rule'),
            ),
          ),
        ],
      );
    },
  );
}
