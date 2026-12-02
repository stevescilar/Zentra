import 'package:flutter/foundation.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../data/services/pdf_export_service.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/bill_reminder.dart';
import '../../../../domain/models/budget.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/loan_bill.dart';
import '../../../../domain/models/savings_goal.dart';
import '../../home/view_models/home_view_model.dart';

class PlanningViewModel extends ChangeNotifier {
  PlanningViewModel({
    required this._repository,
    required PdfExportService pdfExportService,
  }) : _pdfService = pdfExportService {
    _repository.addListener(_onRepoChanged);
  }

  final FinanceRepository _repository;
  final PdfExportService _pdfService;

  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  int _selectedSegment = 0;

  int get selectedMonth => _selectedMonth;
  int get selectedYear => _selectedYear;
  int get selectedSegment => _selectedSegment;

  void setSegment(int index) {
    if (_selectedSegment == index) return;
    _selectedSegment = index;
    notifyListeners();
  }

  String get currency => _repository.currency;
  List<AccountWallet> get wallets => _repository.wallets;
  List<FinanceCategory> get categories => _repository.categories;
  Map<String, FinanceCategory> get categoriesById => _repository.categoriesById;
  Map<String, AccountWallet> get walletsById => _repository.walletsById;
  List<BillReminder> get bills => _repository.bills;
  List<LoanBill> get loans => _repository.loans;
  List<SavingsGoal> get goals => _repository.goals;

  List<BudgetProgressItem> get monthBudgets {
    final cats = _repository.categoriesById;
    return _repository.budgets
        .where((b) => b.year == _selectedYear && b.month == _selectedMonth)
        .map((b) => BudgetProgressItem(
              budget: b,
              spent: _repository.spentForBudget(b),
              category: b.categoryId != null ? cats[b.categoryId!] : null,
            ))
        .toList();
  }

  double get totalUpcomingBillsAmount => _repository.bills
      .where((b) => !b.isPaid)
      .fold(0.0, (sum, b) => sum + b.amount);

  int get overdueBillsCount =>
      _repository.bills.where((b) => b.isOverdue).length;

  double get totalRemainingLoans => _repository.loans
      .where((l) => !l.isSettled)
      .fold(0.0, (sum, l) => sum + l.remainingBalance);

  double get totalMonthlyLoanInstallments => _repository.loans
      .where((l) => !l.isSettled)
      .fold(0.0, (sum, l) => sum + l.installmentAmount);

  int get overdueLoansCount =>
      _repository.loans.where((l) => l.isOverdue).length;

  void stepMonth(int delta) {
    final next = DateTime(_selectedYear, _selectedMonth + delta, 1);
    _selectedYear = next.year;
    _selectedMonth = next.month;
    notifyListeners();
  }

  Future<void> saveBudget(Budget budget) => _repository.saveBudget(budget);
  Future<void> deleteBudget(String id) => _repository.deleteBudget(id);

  Future<void> saveBill(BillReminder bill) => _repository.saveBill(bill);
  Future<void> deleteBill(String id) => _repository.deleteBill(id);
  Future<void> markBillPaid(BillReminder bill) => _repository.markBillPaid(bill);

  Future<void> saveLoan(LoanBill loan) => _repository.saveLoan(loan);
  Future<void> deleteLoan(String id) => _repository.deleteLoan(id);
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

  Future<void> saveGoal(SavingsGoal goal) => _repository.saveGoal(goal);
  Future<void> deleteGoal(String id) => _repository.deleteGoal(id);
  Future<void> contributeToGoal({
    required SavingsGoal goal,
    required double amount,
    required String sourceWalletId,
  }) =>
      _repository.contributeToGoal(
        goal: goal,
        amount: amount,
        sourceWalletId: sourceWalletId,
      );

  Future<void> saveWallet(AccountWallet wallet) =>
      _repository.saveWallet(wallet);

  Future<void> deleteWallet(String walletId) =>
      _repository.deleteWallet(walletId);

  Future<PdfExportResult> exportPlanningPdf() async {
    final budgets = monthBudgets.map((e) => e.budget).toList();
    final spentMap = {
      for (final item in monthBudgets) item.budget.id: item.spent,
    };
    final document = await _pdfService.buildPlanningPdf(
      budgets: budgets,
      bills: bills,
      loans: loans,
      categoriesById: categoriesById,
      walletsById: walletsById,
      budgetSpentById: spentMap,
      currency: currency,
    );
    return _pdfService.savePdfFile(
      prefix: 'zentra_budgets_bills',
      document: document,
    );
  }

  Future<void> sharePdf(PdfExportResult result) =>
      _pdfService.shareExport(result, subject: 'Zentra Budgets, Bills & Loans PDF');

  void _onRepoChanged() => notifyListeners();

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}
