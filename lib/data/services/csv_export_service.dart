import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/account_wallet.dart';
import '../../domain/models/analytics_models.dart';
import '../../domain/models/bill_reminder.dart';
import '../../domain/models/budget.dart';
import '../../domain/models/category.dart';
import '../../domain/models/loan_bill.dart';
import '../../domain/models/transaction_item.dart';

class CsvExportResult {
  const CsvExportResult({
    required this.filePath,
    required this.fileName,
    required this.csvContent,
    required this.rowCount,
  });

  final String filePath;
  final String fileName;
  final String csvContent;
  final int rowCount;
}

class CsvExportService {
  const CsvExportService();

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _fileStampFormat = DateFormat('yyyyMMdd_HHmmss');

  String buildTransactionsCsv({
    required List<TransactionItem> transactions,
    required Map<String, FinanceCategory> categoriesById,
    required Map<String, AccountWallet> walletsById,
    String currency = 'KES',
  }) {
    final rows = <List<dynamic>>[
      [
        'ID',
        'Date',
        'Type',
        'Title',
        'Merchant',
        'Category',
        'Wallet',
        'Target Wallet',
        'Currency',
        'Amount',
        'Fee',
        'Effective Amount',
        'Source',
        'Minor Income',
        'Reference Code',
        'Note',
      ],
    ];

    for (final tx in transactions) {
      final categoryName = categoriesById[tx.categoryId]?.name ?? 'Uncategorized';
      final walletName = walletsById[tx.walletId]?.name ?? 'Unknown';
      final targetWalletName = tx.targetWalletId != null
          ? (walletsById[tx.targetWalletId!]?.name ?? '')
          : '';

      rows.add([
        tx.id,
        _dateFormat.format(tx.date),
        tx.type.label,
        tx.title,
        tx.merchant ?? '',
        categoryName,
        walletName,
        targetWalletName,
        currency,
        tx.amount.toStringAsFixed(2),
        tx.fee.toStringAsFixed(2),
        tx.effectiveAmount.toStringAsFixed(2),
        tx.source.label,
        tx.isMinorIncome ? 'Yes' : 'No',
        tx.referenceCode ?? '',
        tx.note ?? '',
      ]);
    }

    return csv.encode(rows);
  }

  String buildAnalyticsSummaryCsv({
    required AnalyticsSnapshot snapshot,
    String currency = 'KES',
  }) {
    final rows = <List<dynamic>>[
      ['Zentra Analytics Report'],
      ['Granularity', snapshot.granularity.label],
      ['Range', snapshot.rangeLabel],
      ['Currency', currency],
      ['Total Income', snapshot.totalIncome.toStringAsFixed(2)],
      ['Total Expense', snapshot.totalExpense.toStringAsFixed(2)],
      ['Net Savings', snapshot.netSavings.toStringAsFixed(2)],
      ['Savings Rate (%)', (snapshot.savingsRate * 100).toStringAsFixed(1)],
      [],
      ['Period Breakdown'],
      ['Period', 'Full Label', 'Income', 'Expense', 'Net'],
    ];

    for (final b in snapshot.buckets) {
      rows.add([
        b.label,
        b.fullLabel,
        b.income.toStringAsFixed(2),
        b.expense.toStringAsFixed(2),
        b.net.toStringAsFixed(2),
      ]);
    }

    rows.addAll([
      [],
      ['Category Expense Breakdown'],
      ['Category', 'Amount', 'Share (%)', 'Transactions'],
    ]);

    for (final c in snapshot.categoryBreakdown) {
      rows.add([
        c.category.name,
        c.amount.toStringAsFixed(2),
        (c.percentage * 100).toStringAsFixed(1),
        c.transactionCount,
      ]);
    }

    return csv.encode(rows);
  }

  String buildPlanningCsv({
    required List<Budget> budgets,
    required List<BillReminder> bills,
    List<LoanBill> loans = const [],
    required Map<String, FinanceCategory> categoriesById,
    required Map<String, AccountWallet> walletsById,
    required Map<String, double> budgetSpentById,
    String currency = 'KES',
  }) {
    final rows = <List<dynamic>>[
      ['Monthly Budgets ($currency)'],
      ['Name', 'Category', 'Month', 'Year', 'Limit', 'Spent', 'Remaining'],
    ];

    for (final b in budgets) {
      final spent = budgetSpentById[b.id] ?? 0.0;
      final catName = b.categoryId != null
          ? (categoriesById[b.categoryId!]?.name ?? 'Category')
          : 'All Expenses';
      rows.add([
        b.name,
        catName,
        b.month,
        b.year,
        b.limitAmount.toStringAsFixed(2),
        spent.toStringAsFixed(2),
        (b.limitAmount - spent).toStringAsFixed(2),
      ]);
    }

    rows.addAll([
      [],
      ['Bills & Reminders ($currency)'],
      ['Title', 'Due Date', 'Frequency', 'Amount', 'Category', 'Wallet', 'Status', 'Paybill / Account'],
    ]);

    for (final bill in bills) {
      rows.add([
        bill.title,
        DateFormat('yyyy-MM-dd').format(bill.dueDate),
        bill.frequency.label,
        bill.amount.toStringAsFixed(2),
        categoriesById[bill.categoryId]?.name ?? 'Uncategorized',
        walletsById[bill.walletId]?.name ?? 'Unknown',
        bill.isPaid ? 'Paid' : (bill.isOverdue ? 'Overdue' : 'Upcoming'),
        bill.paybillOrAccount ?? '',
      ]);
    }

    if (loans.isNotEmpty) {
      rows.addAll([
        [],
        ['Loan Bills ($currency)'],
        [
          'Loan Title',
          'Lender',
          'Next Due Date',
          'Frequency',
          'Installment',
          'Remaining Balance',
          'Principal',
          'Status',
        ],
      ]);
      for (final loan in loans) {
        rows.add([
          loan.title,
          loan.lender,
          DateFormat('yyyy-MM-dd').format(loan.nextDueDate),
          loan.frequency.label,
          loan.installmentAmount.toStringAsFixed(2),
          loan.remainingBalance.toStringAsFixed(2),
          loan.principalAmount.toStringAsFixed(2),
          loan.isSettled
              ? 'Settled'
              : (loan.isOverdue ? 'Overdue' : 'Active'),
        ]);
      }
    }

    return csv.encode(rows);
  }

  Future<CsvExportResult> saveCsvFile({
    required String prefix,
    required String content,
    required int rowCount,
    Directory? directoryOverride,
  }) async {
    final dir = directoryOverride ?? await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(dir.path, 'zentra_exports'));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }

    final fileName =
        '${prefix}_${_fileStampFormat.format(DateTime.now())}.csv';
    final filePath = p.join(exportsDir.path, fileName);
    final file = File(filePath);
    await file.writeAsString(content);

    return CsvExportResult(
      filePath: filePath,
      fileName: fileName,
      csvContent: content,
      rowCount: rowCount,
    );
  }

  Future<void> shareExport(CsvExportResult result, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(result.filePath, mimeType: 'text/csv')],
        subject: subject ?? 'Zentra CSV Export (${result.fileName})',
        text: 'Exported from Zentra Finance (${result.rowCount} rows)',
      ),
    );
  }
}
