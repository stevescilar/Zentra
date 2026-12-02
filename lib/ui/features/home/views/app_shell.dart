import 'package:flutter/material.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../data/services/pdf_export_service.dart';
import '../../../../domain/models/transaction_item.dart';
import '../../../core/widgets/pdf_export_dialog.dart';
import '../../analytics/view_models/analytics_view_model.dart';
import '../../analytics/views/analytics_view.dart';
import '../../budgets_bills/view_models/planning_view_model.dart';
import '../../budgets_bills/views/planning_view.dart';
import '../../sms_center/view_models/sms_view_model.dart';
import '../../sms_center/views/sms_center_view.dart';
import '../../transactions/view_models/transactions_view_model.dart';
import '../../transactions/views/add_transaction_sheet.dart';
import '../../transactions/views/transactions_view.dart';
import '../view_models/home_view_model.dart';
import 'dashboard_view.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.repository,
    required this.pdfExportService,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final FinanceRepository repository;
  final PdfExportService pdfExportService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  late final HomeViewModel _homeVm;
  late final TransactionsViewModel _txVm;
  late final PlanningViewModel _planningVm;
  late final AnalyticsViewModel _analyticsVm;
  late final SmsViewModel _smsVm;

  @override
  void initState() {
    super.initState();
    _homeVm = HomeViewModel(repository: widget.repository);
    _txVm = TransactionsViewModel(
      repository: widget.repository,
      pdfExportService: widget.pdfExportService,
    );
    _planningVm = PlanningViewModel(
      repository: widget.repository,
      pdfExportService: widget.pdfExportService,
    );
    _analyticsVm = AnalyticsViewModel(
      repository: widget.repository,
      pdfExportService: widget.pdfExportService,
    );
    _smsVm = SmsViewModel(repository: widget.repository);
  }

  @override
  void dispose() {
    _homeVm.dispose();
    _txVm.dispose();
    _planningVm.dispose();
    _analyticsVm.dispose();
    _smsVm.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedIndex = index);
  }

  void _openPlanSegment(int segment) {
    FocusManager.instance.primaryFocus?.unfocus();
    _planningVm.setSegment(segment);
    setState(() => _selectedIndex = 2);
  }

  void _openCategoryInLedger(String categoryId) {
    FocusManager.instance.primaryFocus?.unfocus();
    _txVm.clearFilters();
    _txVm.setTypeFilter(TransactionType.expense);
    _txVm.setCategoryFilter(categoryId);
    setState(() => _selectedIndex = 1);
  }

  Future<void> _openQuickAdd(TransactionType initialType) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final created = await showAddTransactionSheet(
      context: context,
      wallets: widget.repository.wallets,
      categories: widget.repository.categories,
      currency: widget.repository.currency,
      initialType: initialType,
    );
    if (created != null) {
      await widget.repository.addTransaction(created);
    }
  }

  Future<void> _openExportAll() async {
    final res = await _txVm.exportFilteredPdf();
    if (mounted) {
      await showPdfExportResultDialog(
        context: context,
        result: res,
        onShare: _txVm.sharePdf,
      );
    }
  }

  Widget _buildActivePage() {
    final Widget page = switch (_selectedIndex) {
      0 => DashboardView(
          viewModel: _homeVm,
          repository: widget.repository,
          onNavigateTab: _selectTab,
          onNavigatePlanSegment: _openPlanSegment,
          onQuickAdd: _openQuickAdd,
          onOpenExport: _openExportAll,
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
        ),
      1 => TransactionsView(viewModel: _txVm),
      2 => PlanningView(viewModel: _planningVm),
      3 => AnalyticsView(
          viewModel: _analyticsVm,
          onSelectCategory: _openCategoryInLedger,
        ),
      _ => SmsCenterView(viewModel: _smsVm),
    };
    return RepaintBoundary(child: page);
  }

  @override
  Widget build(BuildContext context) {
    final activePage = _buildActivePage();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        final theme = Theme.of(context);
        final fab = isWide
            ? FloatingActionButton.extended(
                elevation: 1,
                onPressed: () => _openQuickAdd(TransactionType.expense),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add'),
              )
            : FloatingActionButton(
                elevation: 1,
                shape: const CircleBorder(),
                tooltip: 'New Transaction',
                onPressed: () => _openQuickAdd(TransactionType.expense),
                child: const Icon(Icons.add_rounded),
              );

        return ListenableBuilder(
          listenable: widget.repository,
          builder: (context, child) {
            final pendingCount = widget.repository.pendingSmsCount;

            if (isWide) {
              return Scaffold(
                resizeToAvoidBottomInset: false,
                floatingActionButton: fab,
                body: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _selectTab,
                      labelType: NavigationRailLabelType.all,
                      leading: const SizedBox(height: 12),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home_rounded),
                          label: Text('Home'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.receipt_long_outlined),
                          selectedIcon: Icon(Icons.receipt_long_rounded),
                          label: Text('Ledger'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.account_balance_wallet_outlined),
                          selectedIcon:
                              Icon(Icons.account_balance_wallet_rounded),
                          label: Text('Plan'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.bar_chart_outlined),
                          selectedIcon: Icon(Icons.bar_chart_rounded),
                          label: Text('Analytics'),
                        ),
                        NavigationRailDestination(
                          icon: Badge(
                            isLabelVisible: pendingCount > 0,
                            label: Text('$pendingCount'),
                            child: const Icon(Icons.sms_outlined),
                          ),
                          selectedIcon: Badge(
                            isLabelVisible: pendingCount > 0,
                            label: Text('$pendingCount'),
                            child: const Icon(Icons.sms_rounded),
                          ),
                          label: const Text('SMS'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: child!),
                  ],
                ),
              );
            }

            return Scaffold(
              resizeToAvoidBottomInset: false,
              floatingActionButton: fab,
              body: child,
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: theme.colorScheme.outline),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      label: 'Ledger',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                      label: 'Plan',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(Icons.bar_chart_rounded),
                      label: 'Analytics',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: pendingCount > 0,
                        label: Text('$pendingCount'),
                        child: const Icon(Icons.sms_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: pendingCount > 0,
                        label: Text('$pendingCount'),
                        child: const Icon(Icons.sms_rounded),
                      ),
                      label: 'SMS',
                    ),
                  ],
                ),
              ),
            );
          },
          child: activePage,
        );
      },
    );
  }
}
