import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import '../../domain/id_generator.dart';
import '../../domain/models/account_wallet.dart';
import '../../domain/models/analytics_models.dart';
import '../../domain/models/bill_reminder.dart';
import '../../domain/models/budget.dart';
import '../../domain/models/category.dart';
import '../../domain/models/loan_bill.dart';
import '../../domain/models/savings_goal.dart';
import '../../domain/models/sms_inbox_item.dart';
import '../../domain/models/sms_rule.dart';
import '../../domain/models/transaction_item.dart';
import '../services/database_service.dart';
import '../services/sms_parser_service.dart';
import '../services/sms_platform_service.dart';

class SmsSyncSummary {
  const SmsSyncSummary({
    required this.scannedCount,
    required this.matchedCount,
    required this.autoAllocatedCount,
    required this.pendingReviewCount,
    this.permissionDenied = false,
  });

  final int scannedCount;
  final int matchedCount;
  final int autoAllocatedCount;
  final int pendingReviewCount;
  final bool permissionDenied;
}

class FinanceRepository extends ChangeNotifier {
  FinanceRepository({
    required DatabaseService databaseService,
    required SmsParserService smsParserService,
    required SmsPlatformService smsPlatformService,
  })  : _dbService = databaseService,
        _parser = smsParserService,
        _smsPlatform = smsPlatformService;

  final DatabaseService _dbService;
  final SmsParserService _parser;
  final SmsPlatformService _smsPlatform;

  StreamSubscription<RawSmsMessage>? _liveSmsSub;

  List<AccountWallet> _wallets = [];
  List<FinanceCategory> _categories = [];
  List<TransactionItem> _transactions = [];
  List<Budget> _budgets = [];
  List<BillReminder> _bills = [];
  List<LoanBill> _loans = [];
  List<SavingsGoal> _goals = [];
  List<SmsRule> _smsRules = [];
  List<SmsInboxItem> _smsInbox = [];
  Map<String, String> _settings = {};

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  List<AccountWallet> get wallets => List.unmodifiable(_wallets);
  List<FinanceCategory> get categories => List.unmodifiable(_categories);
  List<TransactionItem> get transactions => List.unmodifiable(_transactions);
  List<Budget> get budgets => List.unmodifiable(_budgets);
  List<BillReminder> get bills => List.unmodifiable(_bills);
  List<LoanBill> get loans => List.unmodifiable(_loans);
  List<SavingsGoal> get goals => List.unmodifiable(_goals);
  List<SmsRule> get smsRules => List.unmodifiable(_smsRules);
  List<SmsInboxItem> get smsInbox => List.unmodifiable(_smsInbox);

  String get currency => _settings['currency'] ?? 'KES';
  bool get smsMonitorEnabled =>
      (_settings['sms_monitor_enabled'] ?? '1') == '1';
  bool get autoAllocateSms => (_settings['auto_allocate_sms'] ?? '1') == '1';
  bool get demoDataLoaded => (_settings['demo_data_loaded'] ?? '1') == '1';
  bool get hideBalances => (_settings['hide_balances'] ?? '0') == '1';
  bool get isAndroidSmsSupported => _smsPlatform.isSupportedAndroid;

  Future<void> toggleHideBalances() =>
      setSetting('hide_balances', hideBalances ? '0' : '1');

  Map<String, FinanceCategory> get categoriesById => {
        for (final c in _categories) c.id: c,
      };

  Map<String, AccountWallet> get walletsById => {
        for (final w in _wallets) w.id: w,
      };

  int get pendingSmsCount => _smsInbox
      .where((s) => s.status == SmsAllocationStatus.pendingReview)
      .length;

  double get totalNetWorth =>
      _wallets.fold(0.0, (sum, w) => sum + w.balance);

  Future<void> initialize() async {
    await reloadAll();
    _isInitialized = true;

    if (smsMonitorEnabled && _smsPlatform.isSupportedAndroid) {
      final hasPerm = await _smsPlatform.hasPermissions();
      if (hasPerm) {
        _startLiveSmsStream();
      }
    }
    notifyListeners();
  }

  Future<void> reloadAll() async {
    final db = await _dbService.database;

    final walletRows = await db.query('wallets', orderBy: 'is_default DESC, name ASC');
    final catRows = await db.query('categories', orderBy: 'kind ASC, name ASC');
    final txRows = await db.query('transactions', orderBy: 'date DESC, created_at DESC');
    final budgetRows = await db.query('budgets', orderBy: 'year DESC, month DESC, name ASC');
    final billRows = await db.query('bills', orderBy: 'is_paid ASC, due_date ASC');
    final loanRows = await db.query('loans', orderBy: 'is_settled ASC, next_due_date ASC');
    final goalRows = await db.query('savings_goals', orderBy: 'created_at DESC');
    final ruleRows = await db.query('sms_rules', orderBy: 'priority ASC, name ASC');
    final smsRows = await db.query('sms_inbox', orderBy: 'received_at DESC');
    final settingRows = await db.query('app_settings');

    _wallets = walletRows.map(AccountWallet.fromMap).toList();
    _categories = catRows.map(FinanceCategory.fromMap).toList();
    _transactions = txRows.map(TransactionItem.fromMap).toList();
    _budgets = budgetRows.map(Budget.fromMap).toList();
    _bills = billRows.map(BillReminder.fromMap).toList();
    _loans = loanRows.map(LoanBill.fromMap).toList();
    _goals = goalRows.map(SavingsGoal.fromMap).toList();
    _smsRules = ruleRows.map(SmsRule.fromMap).toList();
    _smsInbox = smsRows.map(SmsInboxItem.fromMap).toList();
    _settings = {
      for (final row in settingRows)
        row['key'] as String: row['value'] as String,
    };
    notifyListeners();
  }

  Future<void> setSetting(String key, String value) async {
    _settings[key] = value;
    notifyListeners();

    final db = await _dbService.database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );

    if (key == 'sms_monitor_enabled') {
      if (value == '1' && _smsPlatform.isSupportedAndroid) {
        final hasPerm = await _smsPlatform.hasPermissions();
        if (hasPerm) _startLiveSmsStream();
      } else {
        _liveSmsSub?.cancel();
        _liveSmsSub = null;
        _smsPlatform.stopListening();
      }
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Transactions & Atomic Wallet Balance Updates
  // ---------------------------------------------------------------------------

  Future<TransactionItem> addTransaction(TransactionItem item) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert('transactions', item.toMap());
      await _applyBalanceDelta(txn, item, multiplier: 1);
    });
    await reloadAll();
    return item;
  }

  Future<void> updateTransaction(TransactionItem updated) async {
    final db = await _dbService.database;
    final existing = _transactions.where((t) => t.id == updated.id).firstOrNull;
    await db.transaction((txn) async {
      if (existing != null) {
        await _applyBalanceDelta(txn, existing, multiplier: -1);
      }
      await txn.update(
        'transactions',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );
      await _applyBalanceDelta(txn, updated, multiplier: 1);
    });
    await reloadAll();
  }

  Future<void> deleteTransaction(String id) async {
    final db = await _dbService.database;
    final existing = _transactions.where((t) => t.id == id).firstOrNull;
    await db.transaction((txn) async {
      if (existing != null) {
        await _applyBalanceDelta(txn, existing, multiplier: -1);
      }
      await txn.delete('transactions', where: 'id = ?', whereArgs: [id]);
    });
    await reloadAll();
  }

  Future<void> _applyBalanceDelta(
    sqflite.Transaction txn,
    TransactionItem item, {
    required int multiplier,
  }) async {
    switch (item.type) {
      case TransactionType.expense:
        await _incrementWalletBalance(
          txn,
          item.walletId,
          -item.effectiveAmount * multiplier,
        );
      case TransactionType.income:
        await _incrementWalletBalance(
          txn,
          item.walletId,
          item.amount * multiplier,
        );
      case TransactionType.transfer:
        await _incrementWalletBalance(
          txn,
          item.walletId,
          -(item.amount + item.fee) * multiplier,
        );
        if (item.targetWalletId != null) {
          await _incrementWalletBalance(
            txn,
            item.targetWalletId!,
            item.amount * multiplier,
          );
        }
    }
  }

  Future<void> _incrementWalletBalance(
    sqflite.Transaction txn,
    String walletId,
    double delta,
  ) async {
    await txn.rawUpdate(
      'UPDATE wallets SET balance = balance + ? WHERE id = ?',
      [delta, walletId],
    );
  }

  // ---------------------------------------------------------------------------
  // Wallets & Categories
  // ---------------------------------------------------------------------------

  Future<void> saveWallet(AccountWallet wallet) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      if (wallet.isDefault) {
        await txn.update('wallets', {'is_default': 0});
      }
      await txn.insert(
        'wallets',
        wallet.toMap(),
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    });
    await reloadAll();
  }

  Future<void> deleteWallet(String walletId) async {
    if (_wallets.length <= 1) return;
    final db = await _dbService.database;
    await db.delete('wallets', where: 'id = ?', whereArgs: [walletId]);
    await reloadAll();
  }

  Future<void> saveCategory(FinanceCategory category) async {
    final db = await _dbService.database;
    await db.insert(
      'categories',
      category.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Budgets
  // ---------------------------------------------------------------------------

  Future<void> saveBudget(Budget budget) async {
    final db = await _dbService.database;
    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  Future<void> deleteBudget(String id) async {
    final db = await _dbService.database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
    await reloadAll();
  }

  double spentForBudget(Budget budget) {
    return _transactions
        .where((tx) =>
            tx.type == TransactionType.expense &&
            tx.date.year == budget.year &&
            tx.date.month == budget.month &&
            (budget.categoryId == null || tx.categoryId == budget.categoryId))
        .fold(0.0, (sum, tx) => sum + tx.effectiveAmount);
  }

  // ---------------------------------------------------------------------------
  // Bills & Reminders
  // ---------------------------------------------------------------------------

  Future<void> saveBill(BillReminder bill) async {
    final db = await _dbService.database;
    await db.insert(
      'bills',
      bill.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  Future<void> deleteBill(String id) async {
    final db = await _dbService.database;
    await db.delete('bills', where: 'id = ?', whereArgs: [id]);
    await reloadAll();
  }

  Future<void> markBillPaid(BillReminder bill) async {
    final now = DateTime.now();
    final tx = TransactionItem(
      id: IdGenerator.next('tx'),
      title: bill.title,
      amount: bill.amount,
      type: TransactionType.expense,
      categoryId: bill.categoryId,
      walletId: bill.walletId,
      date: now,
      merchant: bill.title,
      note: bill.paybillOrAccount != null
          ? 'Bill payment (${bill.paybillOrAccount})'
          : 'Bill payment',
      source: TransactionSource.billPayment,
      createdAt: now,
    );

    final updatedBill = bill.frequency == BillFrequency.once
        ? bill.copyWith(isPaid: true, lastPaidDate: now)
        : bill.copyWith(
            isPaid: false,
            lastPaidDate: now,
            dueDate: bill.frequency.nextDueDate(bill.dueDate),
          );

    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert('transactions', tx.toMap());
      await _applyBalanceDelta(txn, tx, multiplier: 1);
      await txn.update(
        'bills',
        updatedBill.toMap(),
        where: 'id = ?',
        whereArgs: [bill.id],
      );
    });
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Loan Bills & Repayments
  // ---------------------------------------------------------------------------

  Future<void> saveLoan(LoanBill loan) async {
    final db = await _dbService.database;
    await db.insert(
      'loans',
      loan.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  Future<void> deleteLoan(String id) async {
    final db = await _dbService.database;
    await db.delete('loans', where: 'id = ?', whereArgs: [id]);
    await reloadAll();
  }

  Future<void> payLoanInstallment({
    required LoanBill loan,
    required double amount,
    required String sourceWalletId,
  }) async {
    if (amount <= 0) return;
    final now = DateTime.now();
    final tx = TransactionItem(
      id: IdGenerator.next('tx'),
      title: 'Loan Payment: ${loan.title}',
      amount: amount,
      type: TransactionType.expense,
      categoryId: loan.categoryId,
      walletId: sourceWalletId,
      date: now,
      merchant: loan.lender.isNotEmpty ? loan.lender : loan.title,
      note: 'Loan installment (${loan.title})',
      source: TransactionSource.billPayment,
      createdAt: now,
    );

    final nextBal =
        (loan.remainingBalance - amount).clamp(0.0, double.infinity);
    final settled = nextBal <= 0.0;
    final updatedLoan = loan.copyWith(
      remainingBalance: nextBal,
      isSettled: settled,
      lastPaidDate: now,
      nextDueDate: settled || loan.frequency == BillFrequency.once
          ? loan.nextDueDate
          : loan.frequency.nextDueDate(loan.nextDueDate),
    );

    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert('transactions', tx.toMap());
      await _applyBalanceDelta(txn, tx, multiplier: 1);
      await txn.update(
        'loans',
        updatedLoan.toMap(),
        where: 'id = ?',
        whereArgs: [loan.id],
      );
    });
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Savings Goals
  // ---------------------------------------------------------------------------

  Future<void> saveGoal(SavingsGoal goal) async {
    final db = await _dbService.database;
    await db.insert(
      'savings_goals',
      goal.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  Future<void> deleteGoal(String id) async {
    final db = await _dbService.database;
    await db.delete('savings_goals', where: 'id = ?', whereArgs: [id]);
    await reloadAll();
  }

  Future<void> contributeToGoal({
    required SavingsGoal goal,
    required double amount,
    required String sourceWalletId,
  }) async {
    if (amount <= 0) return;
    final now = DateTime.now();
    final tx = TransactionItem(
      id: IdGenerator.next('tx'),
      title: 'Saved: ${goal.name}',
      amount: amount,
      type: TransactionType.transfer,
      categoryId: 'cat_fees',
      walletId: sourceWalletId,
      date: now,
      note: 'Contribution toward ${goal.name}',
      source: TransactionSource.goalContribution,
      createdAt: now,
    );

    final updatedGoal = goal.copyWith(
      currentAmount: goal.currentAmount + amount,
    );

    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert('transactions', tx.toMap());
      await _applyBalanceDelta(txn, tx, multiplier: 1);
      await txn.update(
        'savings_goals',
        updatedGoal.toMap(),
        where: 'id = ?',
        whereArgs: [goal.id],
      );
    });
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // SMS Rules, Monitoring & Auto-Allocation
  // ---------------------------------------------------------------------------

  Future<void> saveSmsRule(SmsRule rule) async {
    final db = await _dbService.database;
    await db.insert(
      'sms_rules',
      rule.toMap(),
      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
    );
    await reloadAll();
  }

  Future<void> deleteSmsRule(String id) async {
    final db = await _dbService.database;
    await db.delete('sms_rules', where: 'id = ?', whereArgs: [id]);
    await reloadAll();
  }

  Future<bool> hasSmsPermissions() => _smsPlatform.hasPermissions();

  Future<bool> requestSmsPermissionsAndStart() async {
    final granted = await _smsPlatform.requestPermissions();
    if (granted) {
      await setSetting('sms_monitor_enabled', '1');
      _startLiveSmsStream();
    }
    return granted;
  }

  void _startLiveSmsStream() {
    _liveSmsSub?.cancel();
    _smsPlatform.startListening();
    _liveSmsSub = _smsPlatform.incomingSmsStream.listen((raw) {
      unawaited(ingestSmsMessage(raw));
    });
  }

  Future<SmsSyncSummary> syncAndroidInbox({
    int limit = 400,
    int lookbackDays = 90,
  }) async {
    final hasPerm = await _smsPlatform.hasPermissions();
    if (!hasPerm) {
      return const SmsSyncSummary(
        scannedCount: 0,
        matchedCount: 0,
        autoAllocatedCount: 0,
        pendingReviewCount: 0,
        permissionDenied: true,
      );
    }

    final messages = await _smsPlatform.readInbox(
      since: DateTime.now().subtract(Duration(days: lookbackDays)),
      limit: limit,
    );

    int matched = 0;
    int autoAllocated = 0;
    int pending = 0;

    for (final raw in messages) {
      final result = await ingestSmsMessage(raw, notifyAfter: false);
      if (result != null) {
        matched++;
        if (result.status == SmsAllocationStatus.autoAllocated) {
          autoAllocated++;
        } else if (result.status == SmsAllocationStatus.pendingReview) {
          pending++;
        }
      }
    }

    if (matched > 0) {
      await reloadAll();
    }

    return SmsSyncSummary(
      scannedCount: messages.length,
      matchedCount: matched,
      autoAllocatedCount: autoAllocated,
      pendingReviewCount: pending,
    );
  }

  Future<SmsSyncSummary> clearDataAndScanSms() async {
    await clearDemoData();
    return syncAndroidInbox();
  }

  Future<SmsInboxItem?> ingestSmsMessage(
    RawSmsMessage raw, {
    bool notifyAfter = true,
  }) async {
    final db = await _dbService.database;

    // Deduplicate by platform message id
    if (raw.platformMessageId != null && raw.platformMessageId!.isNotEmpty) {
      final existingId = await db.query(
        'sms_inbox',
        columns: ['id'],
        where: 'platform_message_id = ?',
        whereArgs: [raw.platformMessageId],
        limit: 1,
      );
      if (existingId.isNotEmpty) return null;
    }

    final outcome = _parser.parse(
      message: raw,
      rules: _smsRules,
      categories: _categories,
      wallets: _wallets,
      globalAutoAllocate: autoAllocateSms,
    );
    if (outcome == null) return null;

    var smsItem = outcome.item;

    // Deduplicate by reference code (e.g. M-Pesa confirmation code)
    if (smsItem.parsedReference != null && smsItem.parsedReference!.isNotEmpty) {
      final existingRef = await db.query(
        'sms_inbox',
        columns: ['id'],
        where: 'parsed_reference = ?',
        whereArgs: [smsItem.parsedReference],
        limit: 1,
      );
      if (existingRef.isNotEmpty) return null;
    }

    await db.transaction((txn) async {
      if (outcome.shouldAutoAllocate) {
        final tx = TransactionItem(
          id: IdGenerator.next('tx'),
          title: smsItem.parsedMerchant,
          amount: smsItem.parsedAmount,
          fee: smsItem.parsedFee,
          type: smsItem.parsedType,
          categoryId: smsItem.suggestedCategoryId,
          walletId: smsItem.suggestedWalletId,
          date: smsItem.receivedAt,
          merchant: smsItem.parsedMerchant,
          referenceCode: smsItem.parsedReference,
          rawSms: smsItem.body,
          source: TransactionSource.smsAuto,
          isMinorIncome: smsItem.isMinorIncome,
          createdAt: DateTime.now(),
        );
        await txn.insert('transactions', tx.toMap());
        await _applyBalanceDelta(txn, tx, multiplier: 1);
        smsItem = smsItem.copyWith(linkedTransactionId: tx.id);
      }

      await txn.insert('sms_inbox', smsItem.toMap());
    });

    if (notifyAfter) {
      await reloadAll();
    }
    return smsItem;
  }

  /// Extracts a clean merchant/body keyword from an SMS item that reliably
  /// matches the original SMS body for future auto-allocation.
  String? suggestRuleKeyword(SmsInboxItem item) {
    var candidate = item.parsedMerchant
        .replaceAll(RegExp(r'(\+?254|0[17])\d{7,9}'), '')
        .replaceAll(RegExp(r'[\s.,-]+$'), '')
        .trim();

    final lower = candidate.toLowerCase();
    if (lower.isEmpty ||
        lower == 'sms expense' ||
        lower == 'incoming transfer' ||
        lower.endsWith(' payment') ||
        lower.endsWith(' credit')) {
      return null;
    }

    if (item.body.toLowerCase().contains(lower) && candidate.length >= 3) {
      return candidate;
    }

    if (item.body.toLowerCase().contains('airtime')) {
      return 'airtime';
    }
    return null;
  }

  Future<SmsRule?> approveSmsItem(
    SmsInboxItem item, {
    TransactionType? type,
    String? categoryId,
    String? walletId,
    String? title,
    bool learnRule = true,
    String? customRuleKeyword,
  }) async {
    final finalType = type ?? item.parsedType;
    final finalCatId = categoryId ?? item.suggestedCategoryId;
    final finalWalletId = walletId ?? item.suggestedWalletId;
    final finalTitle = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : item.parsedMerchant;

    final tx = TransactionItem(
      id: IdGenerator.next('tx'),
      title: finalTitle,
      amount: item.parsedAmount,
      fee: item.parsedFee,
      type: finalType,
      categoryId: finalCatId,
      walletId: finalWalletId,
      date: item.receivedAt,
      merchant: item.parsedMerchant,
      referenceCode: item.parsedReference,
      rawSms: item.body,
      source: TransactionSource.smsReview,
      isMinorIncome: finalType == TransactionType.income && item.isMinorIncome,
      createdAt: DateTime.now(),
    );

    final updatedSms = item.copyWith(
      status: SmsAllocationStatus.approved,
      parsedType: finalType,
      suggestedCategoryId: finalCatId,
      suggestedWalletId: finalWalletId,
      linkedTransactionId: tx.id,
    );

    SmsRule? learnedRule;
    if (learnRule && finalType != TransactionType.transfer) {
      final rawKeyword = customRuleKeyword?.trim().isNotEmpty == true
          ? customRuleKeyword!.trim()
          : suggestRuleKeyword(item);

      if (rawKeyword != null &&
          rawKeyword.length >= 3 &&
          item.body.toLowerCase().contains(rawKeyword.toLowerCase())) {
        final senderFilter =
            item.sender.trim().toUpperCase() == 'SMS' ? '' : item.sender.trim();
        final existing = _smsRules.where((r) =>
            r.bodyKeyword.trim().toLowerCase() == rawKeyword.toLowerCase() &&
            r.senderPattern.trim().toLowerCase() == senderFilter.toLowerCase());

        if (existing.isNotEmpty) {
          learnedRule = existing.first.copyWith(
            matchType: finalType,
            categoryId: finalCatId,
            walletId: finalWalletId,
            autoApprove: true,
            isEnabled: true,
          );
        } else {
          learnedRule = SmsRule(
            id: IdGenerator.next('rule_learned'),
            name: 'Learned: $rawKeyword',
            senderPattern: senderFilter,
            bodyKeyword: rawKeyword,
            matchType: finalType,
            categoryId: finalCatId,
            walletId: finalWalletId,
            autoApprove: true,
            priority: 3,
            isEnabled: true,
            isLearned: true,
          );
        }
      }
    }

    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.insert('transactions', tx.toMap());
      await _applyBalanceDelta(txn, tx, multiplier: 1);
      await txn.update(
        'sms_inbox',
        updatedSms.toMap(),
        where: 'id = ?',
        whereArgs: [item.id],
      );
      if (learnedRule != null) {
        await txn.insert(
          'sms_rules',
          learnedRule.toMap(),
          conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
        );
      }
    });
    await reloadAll();
    return learnedRule;
  }

  Future<void> ignoreSmsItem(String smsId) async {
    final db = await _dbService.database;
    await db.update(
      'sms_inbox',
      {'status': SmsAllocationStatus.ignored.name},
      where: 'id = ?',
      whereArgs: [smsId],
    );
    await reloadAll();
  }

  Future<void> undoAutoAllocatedSms(SmsInboxItem item) async {
    final db = await _dbService.database;
    final linkedTx = item.linkedTransactionId != null
        ? _transactions
            .where((t) => t.id == item.linkedTransactionId)
            .firstOrNull
        : null;

    await db.transaction((txn) async {
      if (linkedTx != null) {
        await _applyBalanceDelta(txn, linkedTx, multiplier: -1);
        await txn.delete(
          'transactions',
          where: 'id = ?',
          whereArgs: [linkedTx.id],
        );
      }
      await txn.update(
        'sms_inbox',
        {
          'status': SmsAllocationStatus.pendingReview.name,
          'linked_transaction_id': null,
        },
        where: 'id = ?',
        whereArgs: [item.id],
      );
    });
    await reloadAll();
  }

  // ---------------------------------------------------------------------------
  // Analytics Engine (Daily / Monthly / Yearly)
  // ---------------------------------------------------------------------------

  AnalyticsSnapshot computeAnalytics({
    required AnalyticsGranularity granularity,
    required DateTime anchorDate,
  }) {
    final DateTime rangeStart;
    final DateTime rangeEnd;
    final String rangeLabel;
    final List<PeriodBucket> buckets = [];

    switch (granularity) {
      case AnalyticsGranularity.daily:
        rangeStart = DateTime(anchorDate.year, anchorDate.month, 1);
        final daysInMonth =
            DateTime(anchorDate.year, anchorDate.month + 1, 0).day;
        rangeEnd = DateTime(anchorDate.year, anchorDate.month, daysInMonth, 23, 59, 59);
        rangeLabel = DateFormat('MMMM yyyy').format(anchorDate);

        for (int day = 1; day <= daysInMonth; day++) {
          final start = DateTime(anchorDate.year, anchorDate.month, day);
          final end = DateTime(anchorDate.year, anchorDate.month, day, 23, 59, 59);
          buckets.add(
            _buildBucket(
              label: '$day',
              fullLabel: DateFormat('EEE, MMM d, yyyy').format(start),
              start: start,
              end: end,
            ),
          );
        }

      case AnalyticsGranularity.monthly:
        rangeStart = DateTime(anchorDate.year, 1, 1);
        rangeEnd = DateTime(anchorDate.year, 12, 31, 23, 59, 59);
        rangeLabel = '${anchorDate.year}';

        for (int month = 1; month <= 12; month++) {
          final start = DateTime(anchorDate.year, month, 1);
          final lastDay = DateTime(anchorDate.year, month + 1, 0).day;
          final end = DateTime(anchorDate.year, month, lastDay, 23, 59, 59);
          buckets.add(
            _buildBucket(
              label: DateFormat('MMM').format(start),
              fullLabel: DateFormat('MMMM yyyy').format(start),
              start: start,
              end: end,
            ),
          );
        }

      case AnalyticsGranularity.yearly:
        final startYear = anchorDate.year - 4;
        final endYear = anchorDate.year;
        rangeStart = DateTime(startYear, 1, 1);
        rangeEnd = DateTime(endYear, 12, 31, 23, 59, 59);
        rangeLabel = '$startYear – $endYear';

        for (int yr = startYear; yr <= endYear; yr++) {
          final start = DateTime(yr, 1, 1);
          final end = DateTime(yr, 12, 31, 23, 59, 59);
          buckets.add(
            _buildBucket(
              label: '$yr',
              fullLabel: 'Year $yr',
              start: start,
              end: end,
            ),
          );
        }
    }

    final filteredTx = _transactions
        .where((tx) =>
            !tx.date.isBefore(rangeStart) && !tx.date.isAfter(rangeEnd))
        .toList();

    double totalExpense = 0;
    double totalIncome = 0;
    final Map<String, double> catAmounts = {};
    final Map<String, int> catCounts = {};

    for (final tx in filteredTx) {
      if (tx.type == TransactionType.expense) {
        final amt = tx.effectiveAmount;
        totalExpense += amt;
        catAmounts[tx.categoryId] = (catAmounts[tx.categoryId] ?? 0) + amt;
        catCounts[tx.categoryId] = (catCounts[tx.categoryId] ?? 0) + 1;
      } else if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
      }
    }

    final catMap = categoriesById;
    final breakdown = catAmounts.entries.map((entry) {
      final category = catMap[entry.key] ??
          FinanceCategory(
            id: entry.key,
            name: 'Other',
            kind: CategoryKind.expense,
            iconCode: 0xe57a,
            colorValue: 0xFF64748B,
          );
      return CategorySpend(
        category: category,
        amount: entry.value,
        percentage: totalExpense <= 0 ? 0.0 : (entry.value / totalExpense),
        transactionCount: catCounts[entry.key] ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    final activeBuckets =
        buckets.where((b) => b.expense > 0 || b.income > 0).length;
    final divisor = activeBuckets > 0 ? activeBuckets : buckets.length;

    return AnalyticsSnapshot(
      granularity: granularity,
      rangeLabel: rangeLabel,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      totalExpense: totalExpense,
      totalIncome: totalIncome,
      averageExpensePerBucket: divisor == 0 ? 0.0 : totalExpense / divisor,
      buckets: buckets,
      categoryBreakdown: breakdown,
      transactions: filteredTx,
    );
  }

  PeriodBucket _buildBucket({
    required String label,
    required String fullLabel,
    required DateTime start,
    required DateTime end,
  }) {
    double exp = 0;
    double inc = 0;
    for (final tx in _transactions) {
      if (tx.date.isBefore(start) || tx.date.isAfter(end)) continue;
      if (tx.type == TransactionType.expense) {
        exp += tx.effectiveAmount;
      } else if (tx.type == TransactionType.income) {
        inc += tx.amount;
      }
    }
    return PeriodBucket(
      label: label,
      fullLabel: fullLabel,
      start: start,
      end: end,
      expense: exp,
      income: inc,
    );
  }

  Future<void> clearDemoData() async {
    await _dbService.clearDemoAndUserTransactions();
    await reloadAll();
  }

  @override
  void dispose() {
    _liveSmsSub?.cancel();
    _smsPlatform.dispose();
    super.dispose();
  }
}
