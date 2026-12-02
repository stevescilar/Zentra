import 'package:flutter/foundation.dart';

import '../../../../data/repositories/finance_repository.dart';
import '../../../../data/services/pdf_export_service.dart';
import '../../../../domain/models/account_wallet.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/transaction_item.dart';

class TransactionsViewModel extends ChangeNotifier {
  TransactionsViewModel({
    required this._repository,
    required PdfExportService pdfExportService,
  }) : _pdfService = pdfExportService {
    _repository.addListener(_onRepoChanged);
  }

  final FinanceRepository _repository;
  final PdfExportService _pdfService;

  String _searchQuery = '';
  TransactionType? _typeFilter;
  String? _walletIdFilter;
  String? _categoryIdFilter;
  bool _smsOnly = false;

  String get searchQuery => _searchQuery;
  TransactionType? get typeFilter => _typeFilter;
  String? get walletIdFilter => _walletIdFilter;
  String? get categoryIdFilter => _categoryIdFilter;
  bool get smsOnly => _smsOnly;

  String get currency => _repository.currency;
  List<AccountWallet> get wallets => _repository.wallets;
  List<FinanceCategory> get categories => _repository.categories;
  Map<String, FinanceCategory> get categoriesById => _repository.categoriesById;
  Map<String, AccountWallet> get walletsById => _repository.walletsById;

  List<TransactionItem> get filteredTransactions {
    final q = _searchQuery.trim().toLowerCase();
    return _repository.transactions.where((tx) {
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (_walletIdFilter != null && tx.walletId != _walletIdFilter) return false;
      if (_categoryIdFilter != null && tx.categoryId != _categoryIdFilter) {
        return false;
      }
      if (_smsOnly &&
          tx.source != TransactionSource.smsAuto &&
          tx.source != TransactionSource.smsReview) {
        return false;
      }
      if (q.isNotEmpty) {
        final catName = categoriesById[tx.categoryId]?.name.toLowerCase() ?? '';
        final haystack =
            '${tx.title} ${tx.merchant ?? ''} ${tx.note ?? ''} ${tx.referenceCode ?? ''} $catName'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  double get filteredExpenseTotal => filteredTransactions
      .where((t) => t.type == TransactionType.expense)
      .fold(0.0, (sum, t) => sum + t.effectiveAmount);

  double get filteredIncomeTotal => filteredTransactions
      .where((t) => t.type == TransactionType.income)
      .fold(0.0, (sum, t) => sum + t.amount);

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setTypeFilter(TransactionType? type) {
    _typeFilter = type;
    notifyListeners();
  }

  void setWalletFilter(String? walletId) {
    _walletIdFilter = walletId;
    notifyListeners();
  }

  void setCategoryFilter(String? categoryId) {
    _categoryIdFilter = categoryId;
    notifyListeners();
  }

  void toggleSmsOnly(bool value) {
    _smsOnly = value;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _typeFilter = null;
    _walletIdFilter = null;
    _categoryIdFilter = null;
    _smsOnly = false;
    notifyListeners();
  }

  Future<void> addTransaction(TransactionItem item) =>
      _repository.addTransaction(item);

  Future<void> updateTransaction(TransactionItem item) =>
      _repository.updateTransaction(item);

  Future<void> deleteTransaction(String id) =>
      _repository.deleteTransaction(id);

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

  Future<PdfExportResult> exportFilteredPdf() async {
    final list = filteredTransactions;
    final document = await _pdfService.buildTransactionsPdf(
      transactions: list,
      categoriesById: categoriesById,
      walletsById: walletsById,
      currency: currency,
    );
    return _pdfService.savePdfFile(
      prefix: 'zentra_transactions',
      document: document,
    );
  }

  Future<void> sharePdf(PdfExportResult result) =>
      _pdfService.shareExport(result, subject: 'Zentra Transactions PDF');

  void _onRepoChanged() => notifyListeners();

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}
