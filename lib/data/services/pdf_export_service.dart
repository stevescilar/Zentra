import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/models/account_wallet.dart';
import '../../domain/models/analytics_models.dart';
import '../../domain/models/bill_reminder.dart';
import '../../domain/models/budget.dart';
import '../../domain/models/category.dart';
import '../../domain/models/loan_bill.dart';
import '../../domain/models/transaction_item.dart';

class PdfExportResult {
  const PdfExportResult({
    required this.filePath,
    required this.fileName,
    required this.pdfBytes,
    required this.pageCount,
    required this.itemCount,
    required this.reportTitle,
    this.summaryLines = const [],
  });

  final String filePath;
  final String fileName;
  final Uint8List pdfBytes;
  final int pageCount;
  final int itemCount;
  final String reportTitle;
  final List<String> summaryLines;

  String get fileSizeLabel {
    final kb = pdfBytes.length / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    return '${(kb / 1024).toStringAsFixed(2)} MB';
  }
}

class PdfDocumentData {
  const PdfDocumentData({
    required this.bytes,
    required this.pageCount,
    required this.itemCount,
    required this.reportTitle,
    required this.summaryLines,
  });

  final Uint8List bytes;
  final int pageCount;
  final int itemCount;
  final String reportTitle;
  final List<String> summaryLines;
}

class PdfExportService {
  const PdfExportService();

  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _shortDateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _fileStampFormat = DateFormat('yyyyMMdd_HHmmss');
  static final NumberFormat _amountFormat = NumberFormat('#,##0.00');

  static final PdfColor _inkColor = PdfColor.fromHex('#111827');
  static final PdfColor _mutedColor = PdfColor.fromHex('#6B7280');
  static final PdfColor _borderColor = PdfColor.fromHex('#E5E7EB');
  static final PdfColor _surfaceTint = PdfColor.fromHex('#F4F5F7');
  static final PdfColor _incomeColor = PdfColor.fromHex('#16A34A');
  static final PdfColor _expenseColor = PdfColor.fromHex('#DC2626');

  Future<PdfDocumentData> buildTransactionsPdf({
    required List<TransactionItem> transactions,
    required Map<String, FinanceCategory> categoriesById,
    required Map<String, AccountWallet> walletsById,
    String currency = 'KES',
    String reportSubtitle = 'Filtered Ledger Export',
  }) async {
    double totalIncome = 0;
    double totalExpense = 0;
    for (final tx in transactions) {
      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
      } else if (tx.type == TransactionType.expense) {
        totalExpense += tx.effectiveAmount;
      }
    }
    final netCashflow = totalIncome - totalExpense;

    final doc = _createDocument(title: 'Zentra Transactions Report');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildHeader(
          title: 'Transactions Report',
          subtitle: '$reportSubtitle | Currency: $currency',
          pageNumber: ctx.pageNumber,
        ),
        footer: _buildFooter,
        build: (_) => [
          _buildMetricsRow([
            _MetricBox('Records', '${transactions.length}'),
            _MetricBox(
              'Total Income',
              _formatMoney(totalIncome, currency),
              valueColor: _incomeColor,
            ),
            _MetricBox(
              'Total Expense',
              _formatMoney(totalExpense, currency),
              valueColor: _expenseColor,
            ),
            _MetricBox(
              'Net Cashflow',
              _formatMoney(netCashflow, currency),
              valueColor: netCashflow >= 0 ? _incomeColor : _expenseColor,
            ),
          ]),
          pw.SizedBox(height: 16),
          if (transactions.isEmpty)
            _buildEmptyNotice('No transactions matched this report.')
          else
            _buildStyledTable(
              headers: const [
                'Date',
                'Title / Merchant',
                'Type',
                'Category',
                'Wallet',
                'Amount',
                'Fee',
                'Ref',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(1.35),
                1: pw.FlexColumnWidth(2.2),
                2: pw.FlexColumnWidth(0.95),
                3: pw.FlexColumnWidth(1.2),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.25),
                6: pw.FlexColumnWidth(0.85),
                7: pw.FlexColumnWidth(1.0),
              },
              alignments: const {
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
              },
              data: [
                for (final tx in transactions)
                  [
                    _dateFormat.format(tx.date),
                    _safeText(
                      tx.merchant != null &&
                              tx.merchant!.trim().isNotEmpty &&
                              tx.merchant!.trim() != tx.title.trim()
                          ? '${tx.title} (${tx.merchant})'
                          : tx.title,
                    ),
                    _safeText(tx.type.label),
                    _safeText(
                      categoriesById[tx.categoryId]?.name ?? 'Uncategorized',
                    ),
                    _safeText(
                      tx.targetWalletId != null
                          ? '${walletsById[tx.walletId]?.name ?? 'Wallet'} -> ${walletsById[tx.targetWalletId!]?.name ?? 'Target'}'
                          : (walletsById[tx.walletId]?.name ?? 'Unknown'),
                    ),
                    _formatAmountOnly(tx.amount),
                    _formatAmountOnly(tx.fee),
                    _safeText(tx.referenceCode ?? '-'),
                  ],
              ],
            ),
        ],
      ),
    );

    final bytes = await doc.save();
    return PdfDocumentData(
      bytes: bytes,
      pageCount: doc.document.pdfPageList.pages.length,
      itemCount: transactions.length,
      reportTitle: 'Transactions Report',
      summaryLines: [
        'Total Income: ${_formatMoney(totalIncome, currency)}',
        'Total Expense: ${_formatMoney(totalExpense, currency)}',
        'Net Cashflow: ${_formatMoney(netCashflow, currency)}',
      ],
    );
  }

  Future<PdfDocumentData> buildAnalyticsSummaryPdf({
    required AnalyticsSnapshot snapshot,
    String currency = 'KES',
  }) async {
    final doc = _createDocument(title: 'Zentra Analytics Report');
    final savingsPct = '${(snapshot.savingsRate * 100).toStringAsFixed(1)}%';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildHeader(
          title: 'Zentra Analytics Report',
          subtitle:
              '${_safeText(snapshot.granularity.label)} Summary | ${_safeText(snapshot.rangeLabel)} | Currency: $currency',
          pageNumber: ctx.pageNumber,
        ),
        footer: _buildFooter,
        build: (_) => [
          _buildMetricsRow([
            _MetricBox(
              'Total Income',
              _formatMoney(snapshot.totalIncome, currency),
              valueColor: _incomeColor,
            ),
            _MetricBox(
              'Total Expense',
              _formatMoney(snapshot.totalExpense, currency),
              valueColor: _expenseColor,
            ),
            _MetricBox(
              'Net Savings',
              _formatMoney(snapshot.netSavings, currency),
              valueColor:
                  snapshot.netSavings >= 0 ? _incomeColor : _expenseColor,
            ),
            _MetricBox('Savings Rate', savingsPct),
          ]),
          pw.SizedBox(height: 18),
          _buildSectionTitle('Period Breakdown'),
          pw.SizedBox(height: 6),
          if (snapshot.buckets.isEmpty)
            _buildEmptyNotice('No period buckets available.')
          else
            _buildStyledTable(
              headers: [
                'Period',
                'Full Label',
                'Income ($currency)',
                'Expense ($currency)',
                'Net ($currency)',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(1.0),
                1: pw.FlexColumnWidth(1.8),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FlexColumnWidth(1.3),
                4: pw.FlexColumnWidth(1.3),
              },
              alignments: const {
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              },
              data: [
                for (final b in snapshot.buckets)
                  [
                    _safeText(b.label),
                    _safeText(b.fullLabel),
                    _formatAmountOnly(b.income),
                    _formatAmountOnly(b.expense),
                    _formatAmountOnly(b.net),
                  ],
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSectionTitle('Category Expense Breakdown'),
          pw.SizedBox(height: 6),
          if (snapshot.categoryBreakdown.isEmpty)
            _buildEmptyNotice('No category expenses recorded in this period.')
          else
            _buildStyledTable(
              headers: [
                'Category',
                'Amount ($currency)',
                'Share (%)',
                'Transactions',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(2.4),
                1: pw.FlexColumnWidth(1.5),
                2: pw.FlexColumnWidth(1.0),
                3: pw.FlexColumnWidth(1.0),
              },
              alignments: const {
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
              data: [
                for (final c in snapshot.categoryBreakdown)
                  [
                    _safeText(c.category.name),
                    _formatAmountOnly(c.amount),
                    '${(c.percentage * 100).toStringAsFixed(1)}%',
                    '${c.transactionCount}',
                  ],
              ],
            ),
        ],
      ),
    );

    final bytes = await doc.save();
    return PdfDocumentData(
      bytes: bytes,
      pageCount: doc.document.pdfPageList.pages.length,
      itemCount: snapshot.buckets.length + snapshot.categoryBreakdown.length,
      reportTitle: '${snapshot.granularity.label} Analytics Report',
      summaryLines: [
        'Period: ${snapshot.rangeLabel}',
        'Income: ${_formatMoney(snapshot.totalIncome, currency)}',
        'Expense: ${_formatMoney(snapshot.totalExpense, currency)} (Savings $savingsPct)',
      ],
    );
  }

  Future<PdfDocumentData> buildPlanningPdf({
    required List<Budget> budgets,
    required List<BillReminder> bills,
    List<LoanBill> loans = const [],
    required Map<String, FinanceCategory> categoriesById,
    required Map<String, AccountWallet> walletsById,
    required Map<String, double> budgetSpentById,
    String currency = 'KES',
  }) async {
    final totalUpcomingBills = bills
        .where((b) => !b.isPaid)
        .fold(0.0, (sum, b) => sum + b.amount);
    final totalRemainingLoans = loans
        .where((l) => !l.isSettled)
        .fold(0.0, (sum, l) => sum + l.remainingBalance);

    final doc = _createDocument(title: 'Zentra Budgets, Bills & Loans');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _buildHeader(
          title: 'Budgets, Bills & Loans Report',
          subtitle: 'Financial Commitments Overview | Currency: $currency',
          pageNumber: ctx.pageNumber,
        ),
        footer: _buildFooter,
        build: (_) => [
          _buildMetricsRow([
            _MetricBox('Monthly Budgets', '${budgets.length}'),
            _MetricBox(
              'Unpaid Bills',
              _formatMoney(totalUpcomingBills, currency),
            ),
            _MetricBox('Active Loans', '${loans.where((l) => !l.isSettled).length}'),
            _MetricBox(
              'Loan Balance',
              _formatMoney(totalRemainingLoans, currency),
              valueColor: totalRemainingLoans > 0 ? _expenseColor : _incomeColor,
            ),
          ]),
          pw.SizedBox(height: 18),
          _buildSectionTitle('Monthly Budgets ($currency)'),
          pw.SizedBox(height: 6),
          if (budgets.isEmpty)
            _buildEmptyNotice('No budgets configured for this period.')
          else
            _buildStyledTable(
              headers: const [
                'Name',
                'Category',
                'Period',
                'Limit',
                'Spent',
                'Remaining',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(2.0),
                1: pw.FlexColumnWidth(1.4),
                2: pw.FlexColumnWidth(0.95),
                3: pw.FlexColumnWidth(1.2),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.2),
              },
              alignments: const {
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
              },
              data: [
                for (final b in budgets)
                  () {
                    final spent = budgetSpentById[b.id] ?? 0.0;
                    final catName = b.categoryId != null
                        ? (categoriesById[b.categoryId!]?.name ?? 'Category')
                        : 'All Expenses';
                    return [
                      _safeText(b.name),
                      _safeText(catName),
                      '${b.month.toString().padLeft(2, '0')}/${b.year}',
                      _formatAmountOnly(b.limitAmount),
                      _formatAmountOnly(spent),
                      _formatAmountOnly(b.limitAmount - spent),
                    ];
                  }(),
              ],
            ),
          pw.SizedBox(height: 18),
          _buildSectionTitle('Bills & Reminders ($currency)'),
          pw.SizedBox(height: 6),
          if (bills.isEmpty)
            _buildEmptyNotice('No recurring bills recorded.')
          else
            _buildStyledTable(
              headers: const [
                'Title',
                'Due Date',
                'Frequency',
                'Amount',
                'Wallet',
                'Status',
                'Paybill / Acct',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(1.8),
                1: pw.FlexColumnWidth(1.1),
                2: pw.FlexColumnWidth(1.0),
                3: pw.FlexColumnWidth(1.15),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(0.9),
                6: pw.FlexColumnWidth(1.2),
              },
              alignments: const {3: pw.Alignment.centerRight},
              data: [
                for (final bill in bills)
                  [
                    _safeText(bill.title),
                    _shortDateFormat.format(bill.dueDate),
                    _safeText(bill.frequency.label),
                    _formatAmountOnly(bill.amount),
                    _safeText(walletsById[bill.walletId]?.name ?? 'Unknown'),
                    bill.isPaid
                        ? 'Paid'
                        : (bill.isOverdue ? 'Overdue' : 'Upcoming'),
                    _safeText(bill.paybillOrAccount ?? '-'),
                  ],
              ],
            ),
          if (loans.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            _buildSectionTitle('Loan Bills ($currency)'),
            pw.SizedBox(height: 6),
            _buildStyledTable(
              headers: const [
                'Loan Title',
                'Lender',
                'Next Due',
                'Freq',
                'Installment',
                'Remaining',
                'Principal',
                'Status',
              ],
              columnWidths: const {
                0: pw.FlexColumnWidth(1.6),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(1.05),
                3: pw.FlexColumnWidth(0.85),
                4: pw.FlexColumnWidth(1.1),
                5: pw.FlexColumnWidth(1.15),
                6: pw.FlexColumnWidth(1.15),
                7: pw.FlexColumnWidth(0.85),
              },
              alignments: const {
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
              },
              data: [
                for (final loan in loans)
                  [
                    _safeText(loan.title),
                    _safeText(loan.lender),
                    _shortDateFormat.format(loan.nextDueDate),
                    _safeText(loan.frequency.label),
                    _formatAmountOnly(loan.installmentAmount),
                    _formatAmountOnly(loan.remainingBalance),
                    _formatAmountOnly(loan.principalAmount),
                    loan.isSettled
                        ? 'Settled'
                        : (loan.isOverdue ? 'Overdue' : 'Active'),
                  ],
              ],
            ),
          ],
        ],
      ),
    );

    final bytes = await doc.save();
    return PdfDocumentData(
      bytes: bytes,
      pageCount: doc.document.pdfPageList.pages.length,
      itemCount: budgets.length + bills.length + loans.length,
      reportTitle: 'Budgets, Bills & Loans Report',
      summaryLines: [
        'Budgets tracked: ${budgets.length}',
        'Unpaid bills total: ${_formatMoney(totalUpcomingBills, currency)}',
        'Remaining loans: ${_formatMoney(totalRemainingLoans, currency)}',
      ],
    );
  }

  Future<PdfExportResult> savePdfFile({
    required String prefix,
    required PdfDocumentData document,
    Directory? directoryOverride,
  }) async {
    final dir = directoryOverride ?? await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(dir.path, 'zentra_exports'));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }

    final fileName =
        '${prefix}_${_fileStampFormat.format(DateTime.now())}.pdf';
    final filePath = p.join(exportsDir.path, fileName);
    final file = File(filePath);
    await file.writeAsBytes(document.bytes, flush: true);

    return PdfExportResult(
      filePath: filePath,
      fileName: fileName,
      pdfBytes: document.bytes,
      pageCount: document.pageCount,
      itemCount: document.itemCount,
      reportTitle: document.reportTitle,
      summaryLines: document.summaryLines,
    );
  }

  Future<void> shareExport(PdfExportResult result, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(result.filePath, mimeType: 'application/pdf')],
        subject: subject ?? 'Zentra PDF Report (${result.fileName})',
        text:
            'Exported ${result.reportTitle} from Zentra Finance (${result.itemCount} records, ${result.fileSizeLabel})',
      ),
    );
  }

  pw.Document _createDocument({required String title}) {
    return pw.Document(
      title: title,
      author: 'Zentra Finance',
      creator: 'Zentra Personal Finance',
    );
  }

  pw.Widget _buildHeader({
    required String title,
    required String subtitle,
    required int pageNumber,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      margin: const pw.EdgeInsets.only(bottom: 14),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderColor, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'ZENTRA FINANCE',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.4,
                  color: _mutedColor,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                _safeText(title),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: _inkColor,
                ),
              ),
              if (pageNumber == 1) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  _safeText(subtitle),
                  style: pw.TextStyle(fontSize: 9, color: _mutedColor),
                ),
              ],
            ],
          ),
          pw.Text(
            'Generated ${_dateFormat.format(DateTime.now())}',
            style: pw.TextStyle(fontSize: 8.5, color: _mutedColor),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context ctx) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      margin: const pw.EdgeInsets.only(top: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _borderColor, width: 0.75),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Zentra On-Device Financial Report',
            style: pw.TextStyle(fontSize: 8, color: _mutedColor),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: pw.TextStyle(fontSize: 8, color: _mutedColor),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildMetricsRow(List<_MetricBox> boxes) {
    return pw.Row(
      children: [
        for (int i = 0; i < boxes.length; i++) ...[
          if (i > 0) pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _surfaceTint,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.75),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _safeText(boxes[i].label),
                    style: pw.TextStyle(fontSize: 8, color: _mutedColor),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    _safeText(boxes[i].value),
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: boxes[i].valueColor ?? _inkColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  pw.Widget _buildSectionTitle(String title) {
    return pw.Text(
      _safeText(title),
      style: pw.TextStyle(
        fontSize: 11.5,
        fontWeight: pw.FontWeight.bold,
        color: _inkColor,
      ),
    );
  }

  pw.Widget _buildEmptyNotice(String message) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _surfaceTint,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _borderColor, width: 0.75),
      ),
      child: pw.Text(
        _safeText(message),
        style: pw.TextStyle(fontSize: 9.5, color: _mutedColor),
      ),
    );
  }

  pw.Widget _buildStyledTable({
    required List<String> headers,
    required List<List<String>> data,
    Map<int, pw.TableColumnWidth>? columnWidths,
    Map<int, pw.Alignment>? alignments,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers.map(_safeText).toList(),
      data: data,
      columnWidths: columnWidths,
      cellAlignments: alignments ?? const {},
      headerStyle: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: pw.BoxDecoration(color: _inkColor),
      cellStyle: pw.TextStyle(fontSize: 8, color: _inkColor),
      rowDecoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderColor, width: 0.5),
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: _surfaceTint,
        border: pw.Border(
          bottom: pw.BorderSide(color: _borderColor, width: 0.5),
        ),
      ),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      headerPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    );
  }

  static String _formatAmountOnly(double amount) => _amountFormat.format(amount);

  static String _formatMoney(double amount, String currency) =>
      '${_safeText(currency)} ${_amountFormat.format(amount)}';

  static String _safeText(String input) {
    final normalized = input
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('•', '*')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('\u00A0', ' ');

    final buffer = StringBuffer();
    for (final rune in normalized.runes) {
      if ((rune >= 0x20 && rune <= 0x7E) || (rune >= 0xA0 && rune <= 0xFF)) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x0A || rune == 0x0D || rune == 0x09) {
        buffer.write(' ');
      }
    }
    final result = buffer.toString().trim();
    return result.isEmpty ? '-' : result;
  }
}

class _MetricBox {
  const _MetricBox(this.label, this.value, {this.valueColor});

  final String label;
  final String value;
  final PdfColor? valueColor;
}
