import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zentra/data/repositories/finance_repository.dart';
import 'package:zentra/data/services/database_service.dart';
import 'package:zentra/data/services/pdf_export_service.dart';
import 'package:zentra/data/services/sms_parser_service.dart';
import 'package:zentra/data/services/sms_platform_service.dart';
import 'package:zentra/domain/models/analytics_models.dart';
import 'package:zentra/domain/models/transaction_item.dart';

void main() {
  late DatabaseService dbService;
  late FinanceRepository repo;

  setUp(() async {
    dbService = DatabaseService(inMemory: true);
    repo = FinanceRepository(
      databaseService: dbService,
      smsParserService: const SmsParserService(),
      smsPlatformService: SmsPlatformService(),
    );
    await repo.initialize();
  });

  tearDown(() async {
    repo.dispose();
    await dbService.close();
  });

  group('FinanceRepository & Analytics & PDF', () {
    test('loads seeded wallets, categories, bills, budgets, goals, and rules', () {
      expect(repo.wallets.length, greaterThanOrEqualTo(4));
      expect(repo.categories.length, greaterThanOrEqualTo(10));
      expect(repo.bills, isNotEmpty);
      expect(repo.budgets, isNotEmpty);
      expect(repo.goals, isNotEmpty);
      expect(repo.smsRules, isNotEmpty);
    });

    test('adding and deleting expense updates wallet balance atomically', () async {
      final mpesaBefore =
          repo.wallets.firstWhere((w) => w.id == 'wallet_mpesa').balance;

      final tx = TransactionItem(
        id: 'tx_test_1',
        title: 'Test Lunch',
        amount: 500,
        fee: 10,
        type: TransactionType.expense,
        categoryId: 'cat_dining',
        walletId: 'wallet_mpesa',
        date: DateTime.now(),
        createdAt: DateTime.now(),
      );

      await repo.addTransaction(tx);
      final mpesaAfterAdd =
          repo.wallets.firstWhere((w) => w.id == 'wallet_mpesa').balance;
      expect(mpesaAfterAdd, closeTo(mpesaBefore - 510, 0.01));

      await repo.deleteTransaction('tx_test_1');
      final mpesaAfterDelete =
          repo.wallets.firstWhere((w) => w.id == 'wallet_mpesa').balance;
      expect(mpesaAfterDelete, closeTo(mpesaBefore, 0.01));
    });

    test('deduplicates SMS ingestion by reference code', () async {
      final raw = RawSmsMessage(
        platformMessageId: 'msg_100',
        sender: 'MPESA',
        body:
            'ZZ99K1L2M3 Confirmed. Ksh950.00 paid to NAIVAS SUPERMARKET. on 01/12/26 at 5:00 PM. New M-PESA balance is Ksh25,000.00.',
        receivedAt: DateTime.now(),
      );

      final first = await repo.ingestSmsMessage(raw);
      final duplicate = await repo.ingestSmsMessage(
        RawSmsMessage(
          platformMessageId: 'msg_101',
          sender: raw.sender,
          body: raw.body,
          receivedAt: raw.receivedAt,
        ),
      );

      expect(first, isNotNull);
      expect(duplicate, isNull);
    });

    test('computes daily, monthly, and yearly analytics and exports PDF', () async {
      final now = DateTime.now();
      final daily = repo.computeAnalytics(
        granularity: AnalyticsGranularity.daily,
        anchorDate: now,
      );
      final monthly = repo.computeAnalytics(
        granularity: AnalyticsGranularity.monthly,
        anchorDate: now,
      );
      final yearly = repo.computeAnalytics(
        granularity: AnalyticsGranularity.yearly,
        anchorDate: now,
      );

      expect(daily.buckets.length, DateTime(now.year, now.month + 1, 0).day);
      expect(monthly.buckets.length, 12);
      expect(yearly.buckets.length, 5);
      expect(monthly.totalExpense, greaterThan(0));
      expect(monthly.totalIncome, greaterThan(0));

      const pdfService = PdfExportService();
      final txDoc = await pdfService.buildTransactionsPdf(
        transactions: repo.transactions,
        categoriesById: repo.categoriesById,
        walletsById: repo.walletsById,
      );
      final analyticsDoc =
          await pdfService.buildAnalyticsSummaryPdf(snapshot: monthly);
      final planningDoc = await pdfService.buildPlanningPdf(
        budgets: repo.budgets,
        bills: repo.bills,
        loans: repo.loans,
        categoriesById: repo.categoriesById,
        walletsById: repo.walletsById,
        budgetSpentById: {
          for (final b in repo.budgets) b.id: repo.spentForBudget(b),
        },
      );

      expect(utf8.decode(txDoc.bytes.sublist(0, 5)), '%PDF-');
      expect(utf8.decode(analyticsDoc.bytes.sublist(0, 5)), '%PDF-');
      expect(utf8.decode(planningDoc.bytes.sublist(0, 5)), '%PDF-');
      expect(txDoc.pageCount, greaterThanOrEqualTo(1));
      expect(analyticsDoc.pageCount, greaterThanOrEqualTo(1));
      expect(planningDoc.pageCount, greaterThanOrEqualTo(1));

      final tempDir = await Directory.systemTemp.createTemp('zentra_pdf_test_');
      try {
        final saved = await pdfService.savePdfFile(
          prefix: 'zentra_test',
          document: txDoc,
          directoryOverride: tempDir,
        );
        expect(saved.fileName.endsWith('.pdf'), isTrue);
        expect(await File(saved.filePath).exists(), isTrue);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('marking a recurring bill paid creates expense and advances due date', () async {
      final bill = repo.bills.first;
      final oldDue = bill.dueDate;
      final txCountBefore = repo.transactions.length;

      await repo.markBillPaid(bill);

      expect(repo.transactions.length, txCountBefore + 1);
      final updatedBill = repo.bills.firstWhere((b) => b.id == bill.id);
      expect(updatedBill.dueDate.isAfter(oldDue), isTrue);
    });

    test('learns an auto-allocation rule when user approves a reviewed SMS',
        () async {
      // Disable global auto-allocate briefly so an unfamiliar merchant lands in Review
      await repo.setSetting('auto_allocate_sms', '0');

      final first = await repo.ingestSmsMessage(
        RawSmsMessage(
          platformMessageId: 'learn_msg_1',
          sender: 'MPESA',
          body:
              'LL11AA22BB Confirmed. Ksh1,200.00 paid to KWA MATHE HARDWARE. on 01/12/26 at 10:00 AM. New M-PESA balance is Ksh18,000.00.',
          receivedAt: DateTime.now(),
        ),
      );

      expect(first, isNotNull);
      expect(first!.status.name, 'pendingReview');

      final learned = await repo.approveSmsItem(
        first,
        type: TransactionType.expense,
        categoryId: 'cat_shopping',
        walletId: 'wallet_mpesa',
        learnRule: true,
      );

      expect(learned, isNotNull);
      expect(learned!.isLearned, isTrue);
      expect(learned.bodyKeyword, 'KWA MATHE HARDWARE');
      expect(repo.smsRules.any((r) => r.id == learned.id), isTrue);

      // Re-enable global auto-allocate and verify next similar SMS auto-allocates
      await repo.setSetting('auto_allocate_sms', '1');
      final second = await repo.ingestSmsMessage(
        RawSmsMessage(
          platformMessageId: 'learn_msg_2',
          sender: 'MPESA',
          body:
              'LL22CC33DD Confirmed. Ksh2,450.00 paid to KWA MATHE HARDWARE. on 01/12/26 at 4:00 PM. New M-PESA balance is Ksh15,550.00.',
          receivedAt: DateTime.now(),
        ),
      );

      expect(second, isNotNull);
      expect(second!.status.name, 'autoAllocated');
      expect(second.suggestedCategoryId, 'cat_shopping');
      expect(second.matchedRuleName, 'Learned: KWA MATHE HARDWARE');
      expect(second.linkedTransactionId, isNotNull);

      // Re-reviewing and changing category updates the learned rule instead of duplicating
      await repo.undoAutoAllocatedSms(second);
      final pendingAgain = repo.smsInbox.firstWhere((s) => s.id == second.id);
      final updatedRule = await repo.approveSmsItem(
        pendingAgain,
        type: TransactionType.expense,
        categoryId: 'cat_utilities',
        walletId: 'wallet_mpesa',
        learnRule: true,
      );

      expect(updatedRule, isNotNull);
      expect(updatedRule!.id, learned.id);
      expect(updatedRule.categoryId, 'cat_utilities');
    });

    test('paying a loan installment reduces balance, records expense, and advances due date',
        () async {
      expect(repo.loans, isNotEmpty);
      final loan = repo.loans.first;
      final oldBalance = loan.remainingBalance;
      final oldDue = loan.nextDueDate;
      final walletBefore =
          repo.wallets.firstWhere((w) => w.id == loan.walletId).balance;

      await repo.payLoanInstallment(
        loan: loan,
        amount: loan.installmentAmount,
        sourceWalletId: loan.walletId,
      );

      final updatedLoan = repo.loans.firstWhere((l) => l.id == loan.id);
      final walletAfter =
          repo.wallets.firstWhere((w) => w.id == loan.walletId).balance;

      expect(
        updatedLoan.remainingBalance,
        closeTo(oldBalance - loan.installmentAmount, 0.01),
      );
      expect(updatedLoan.nextDueDate.isAfter(oldDue), isTrue);
      expect(
        walletAfter,
        closeTo(walletBefore - loan.installmentAmount, 0.01),
      );
    });
  });
}
