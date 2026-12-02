import 'package:flutter/foundation.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/bill_reminder.dart';
import '../../../../domain/models/budget.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/loan_bill.dart';
import '../../../../domain/models/savings_goal.dart';
import '../../../../domain/models/transaction_item.dart';

class BudgetProgressItem {
  const BudgetProgressItem({
    required this.budget,
    required this.spent,
    this.category,
  });

  final Budget budget;
  final double spent;
  final FinanceCategory? category;

  double get ratio =>
      budget.limitAmount <= 0 ? 0.0 : (spent / budget.limitAmount);
  double get clampedProgress => ratio.clamp(0.0, 1.0);
  double get remaining => budget.limitAmount - spent;
  bool get isOverBudget => spent > budget.limitAmount;
  bool get isNearLimit => !isOverBudget && ratio >= budget.alertThreshold;
}

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._repository}) {
    _repository.addListener(_onRepoChanged);
  }

  final FinanceRepository _repository;

  void _onRepoChanged() => notifyListeners();

  String get currency => _repository.currency;
  double get totalNetWorth => _repository.totalNetWorth;
  List<AccountWallet> get wallets => _repository.wallets;
  Map<String, FinanceCategory> get categoriesById => _repository.categoriesById;
  Map<String, AccountWallet> get walletsById => _repository.walletsById;
  int get pendingSmsCount => _repository.pendingSmsCount;
  bool get smsMonitorEnabled => _repository.smsMonitorEnabled;
  bool get demoDataLoaded => _repository.demoDataLoaded;
  bool get hideBalances => _repository.hideBalances;

  Future<void> toggleHideBalances() => _repository.toggleHideBalances();

  Future<SmsSyncSummary> pullToSync() async {
    if (_repository.isAndroidSmsSupported &&
        await _repository.hasSmsPermissions()) {
      return _repository.syncAndroidInbox();
    }
    await _repository.reloadAll();
    return const SmsSyncSummary(
      scannedCount: 0,
      matchedCount: 0,
      autoAllocatedCount: 0,
      pendingReviewCount: 0,
    );
  }

  double get currentMonthExpense {
    final now = DateTime.now();
    return _repository.transactions
        .where((tx) =>
            tx.type == TransactionType.expense &&
            tx.date.year == now.year &&
            tx.date.month == now.month)
        .fold(0.0, (sum, tx) => sum + tx.effectiveAmount);
  }

  double get currentMonthIncome {
    final now = DateTime.now();
    return _repository.transactions
        .where((tx) =>
            tx.type == TransactionType.income &&
            tx.date.year == now.year &&
            tx.date.month == now.month)
        .fold(0.0, (sum, tx) => sum + tx.amount);
  }

  double get todayExpense {
    final now = DateTime.now();
    return _repository.transactions
        .where((tx) =>
            tx.type == TransactionType.expense &&
            tx.date.year == now.year &&
            tx.date.month == now.month &&
            tx.date.day == now.day)
        .fold(0.0, (sum, tx) => sum + tx.effectiveAmount);
  }

  List<TransactionItem> get recentTransactions =>
      _repository.transactions.take(6).toList();

  List<BillReminder> get upcomingBills => _repository.bills
      .where((b) => !b.isPaid)
      .take(4)
      .toList();

  List<LoanBill> get activeLoans => _repository.loans
      .where((l) => !l.isSettled)
      .take(3)
      .toList();

  double get totalDebtRemaining => _repository.loans
      .where((l) => !l.isSettled)
      .fold(0.0, (sum, l) => sum + l.remainingBalance);

  List<BudgetProgressItem> get currentMonthBudgets {
    final now = DateTime.now();
    final cats = _repository.categoriesById;
    return _repository.budgets
        .where((b) => b.year == now.year && b.month == now.month)
        .map((b) => BudgetProgressItem(
              budget: b,
              spent: _repository.spentForBudget(b),
              category: b.categoryId != null ? cats[b.categoryId!] : null,
            ))
        .toList();
  }

  List<SavingsGoal> get topGoals => _repository.goals.take(2).toList();

  Future<void> markBillPaid(BillReminder bill) => _repository.markBillPaid(bill);

  Future<void> payLoanInstallment({
    required LoanBill loan,
    required double amount,
    required String sourceWalletId,
  }) =>
      _repository.payLoanInstallment(
        loan: loan,
        amount: amount,
        sourceWalletId: sourceWalletId,
      );

  Future<void> clearDemoData() => _repository.clearDemoData();

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}
