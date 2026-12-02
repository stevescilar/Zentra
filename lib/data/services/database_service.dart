import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../domain/models/account_wallet.dart';
import '../../domain/models/bill_reminder.dart';
import '../../domain/models/budget.dart';
import '../../domain/models/category.dart';
import '../../domain/models/loan_bill.dart';
import '../../domain/models/savings_goal.dart';
import '../../domain/models/sms_inbox_item.dart';
import '../../domain/models/sms_rule.dart';
import '../../domain/models/transaction_item.dart';

class DatabaseService {
  DatabaseService({this.inMemory = false, this.customPath});

  final bool inMemory;
  final String? customPath;
  sqflite.Database? _db;
  static bool _ffiInitialized = false;

  Future<sqflite.Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<sqflite.Database> _open() async {
    sqflite.DatabaseFactory factory;
    if (inMemory || Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      if (!_ffiInitialized) {
        sqfliteFfiInit();
        _ffiInitialized = true;
      }
      factory = databaseFactoryFfi;
    } else {
      factory = sqflite.databaseFactory;
    }

    final String dbPath;
    if (inMemory) {
      dbPath = sqflite.inMemoryDatabasePath;
    } else if (customPath != null) {
      dbPath = customPath!;
    } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final dir = await getApplicationSupportDirectory();
      dbPath = p.join(dir.path, 'zentra_finance.db');
    } else {
      final basePath = await sqflite.getDatabasesPath();
      dbPath = p.join(basePath, 'zentra_finance.db');
    }

    return factory.openDatabase(
      dbPath,
      options: sqflite.OpenDatabaseOptions(
        version: 3,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onUpgrade(
    sqflite.Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE sms_rules ADD COLUMN is_learned INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 3) {
      await _createLoansTable(db);
      await db.insert(
        'categories',
        _loansCategory().toMap(),
        conflictAlgorithm: sqflite.ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _createLoansTable(sqflite.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS loans (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        lender TEXT NOT NULL DEFAULT '',
        principal_amount REAL NOT NULL,
        remaining_balance REAL NOT NULL,
        installment_amount REAL NOT NULL,
        interest_rate REAL NOT NULL DEFAULT 0,
        next_due_date INTEGER NOT NULL,
        frequency TEXT NOT NULL DEFAULT 'monthly',
        wallet_id TEXT NOT NULL,
        category_id TEXT NOT NULL DEFAULT 'cat_loans',
        is_settled INTEGER NOT NULL DEFAULT 0,
        last_paid_date INTEGER,
        note TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  FinanceCategory _loansCategory() => FinanceCategory(
        id: 'cat_loans',
        name: 'Loans & Debt',
        kind: CategoryKind.expense,
        iconCode: Icons.request_quote_rounded.codePoint,
        colorValue: 0xFFDC2626,
        keywords: const [
          'loan',
          'fuliza',
          'm-shwari',
          'mshwari',
          'kcb mpesa',
          'kcb m-pesa',
          'tala',
          'branch',
          'sacco',
          'helb',
          'repay',
          'installment',
        ],
        isDefault: true,
      );

  Future<void> _onCreate(sqflite.Database db, int version) async {
    await db.execute('''
      CREATE TABLE wallets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        balance REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'KES',
        color_value INTEGER NOT NULL,
        icon_code INTEGER NOT NULL,
        account_number_hint TEXT,
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        icon_code INTEGER NOT NULL,
        color_value INTEGER NOT NULL,
        keywords TEXT NOT NULL DEFAULT '',
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        fee REAL NOT NULL DEFAULT 0,
        type TEXT NOT NULL,
        category_id TEXT NOT NULL,
        wallet_id TEXT NOT NULL,
        target_wallet_id TEXT,
        date INTEGER NOT NULL,
        note TEXT,
        merchant TEXT,
        reference_code TEXT,
        raw_sms TEXT,
        source TEXT NOT NULL DEFAULT 'manual',
        is_minor_income INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_tx_date ON transactions(date DESC)');
    await db.execute('CREATE INDEX idx_tx_type ON transactions(type)');
    await db.execute('CREATE INDEX idx_tx_ref ON transactions(reference_code)');

    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        category_id TEXT,
        name TEXT NOT NULL,
        limit_amount REAL NOT NULL,
        year INTEGER NOT NULL,
        month INTEGER NOT NULL,
        alert_threshold REAL NOT NULL DEFAULT 0.8
      )
    ''');

    await db.execute('''
      CREATE TABLE bills (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        wallet_id TEXT NOT NULL,
        due_date INTEGER NOT NULL,
        frequency TEXT NOT NULL DEFAULT 'monthly',
        is_paid INTEGER NOT NULL DEFAULT 0,
        last_paid_date INTEGER,
        reminder_days_before INTEGER NOT NULL DEFAULT 3,
        paybill_or_account TEXT,
        note TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE savings_goals (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        target_amount REAL NOT NULL,
        current_amount REAL NOT NULL DEFAULT 0,
        target_date INTEGER,
        wallet_id TEXT NOT NULL,
        color_value INTEGER NOT NULL,
        icon_code INTEGER NOT NULL,
        note TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_rules (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        sender_pattern TEXT NOT NULL DEFAULT '',
        body_keyword TEXT NOT NULL,
        match_type TEXT NOT NULL,
        category_id TEXT NOT NULL,
        wallet_id TEXT NOT NULL,
        auto_approve INTEGER NOT NULL DEFAULT 1,
        priority INTEGER NOT NULL DEFAULT 10,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        is_learned INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE sms_inbox (
        id TEXT PRIMARY KEY,
        platform_message_id TEXT,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at INTEGER NOT NULL,
        parsed_type TEXT NOT NULL,
        parsed_amount REAL NOT NULL,
        parsed_fee REAL NOT NULL DEFAULT 0,
        parsed_merchant TEXT NOT NULL,
        parsed_reference TEXT,
        parsed_balance_after REAL,
        suggested_category_id TEXT NOT NULL,
        suggested_wallet_id TEXT NOT NULL,
        confidence REAL NOT NULL,
        status TEXT NOT NULL,
        linked_transaction_id TEXT,
        matched_rule_name TEXT,
        is_minor_income INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_sms_ref ON sms_inbox(parsed_reference)');
    await db.execute(
        'CREATE INDEX idx_sms_platform ON sms_inbox(platform_message_id)');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await _createLoansTable(db);

    await _seedCoreDefaults(db);
    await _seedDemoDataset(db);
  }

  Future<void> _seedCoreDefaults(sqflite.Database db) async {
    final now = DateTime.now();

    final wallets = [
      AccountWallet(
        id: 'wallet_mpesa',
        name: 'M-Pesa',
        type: WalletType.mobileMoney,
        balance: 28450,
        currency: 'KES',
        colorValue: 0xFF059669,
        iconCode: Icons.phone_android_rounded.codePoint,
        accountNumberHint: 'Safaricom Mobile',
        isDefault: true,
        createdAt: now,
      ),
      AccountWallet(
        id: 'wallet_equity',
        name: 'Equity Bank',
        type: WalletType.bank,
        balance: 142800,
        currency: 'KES',
        colorValue: 0xFF4F46E5,
        iconCode: Icons.account_balance_rounded.codePoint,
        accountNumberHint: '•••• 4821',
        createdAt: now,
      ),
      AccountWallet(
        id: 'wallet_cash',
        name: 'Cash Wallet',
        type: WalletType.cash,
        balance: 6400,
        currency: 'KES',
        colorValue: 0xFFD97706,
        iconCode: Icons.payments_rounded.codePoint,
        accountNumberHint: 'Physical Cash',
        createdAt: now,
      ),
      AccountWallet(
        id: 'wallet_card',
        name: 'Visa Card',
        type: WalletType.card,
        balance: 19200,
        currency: 'KES',
        colorValue: 0xFF0284C7,
        iconCode: Icons.credit_card_rounded.codePoint,
        accountNumberHint: '•••• 9104',
        createdAt: now,
      ),
    ];

    for (final w in wallets) {
      await db.insert('wallets', w.toMap());
    }

    final categories = [
      FinanceCategory(
        id: 'cat_groceries',
        name: 'Groceries & Market',
        kind: CategoryKind.expense,
        iconCode: Icons.shopping_basket_rounded.codePoint,
        colorValue: 0xFF10B981,
        keywords: [
          'naivas',
          'carrefour',
          'quickmart',
          'chandarana',
          'cleanshelf',
          'supermarket',
          'market',
          'groceries',
          'greens'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_dining',
        name: 'Dining & Coffee',
        kind: CategoryKind.expense,
        iconCode: Icons.restaurant_rounded.codePoint,
        colorValue: 0xFFF97316,
        keywords: [
          'java',
          'kfc',
          'artcaffe',
          'glovo',
          'uber eats',
          'chicken inn',
          'cafe',
          'restaurant',
          'hotel',
          'bakery'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_transport',
        name: 'Transport & Fuel',
        kind: CategoryKind.expense,
        iconCode: Icons.directions_car_rounded.codePoint,
        colorValue: 0xFF3B82F6,
        keywords: [
          'uber',
          'bolt',
          'little',
          'total',
          'shell',
          'rubis',
          'ola',
          'super metro',
          'matatu',
          'fuel',
          'parking',
          'expressway'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_utilities',
        name: 'Utilities & Power',
        kind: CategoryKind.expense,
        iconCode: Icons.bolt_rounded.codePoint,
        colorValue: 0xFFEAB308,
        keywords: [
          'kplc',
          'kenya power',
          'token',
          'water',
          'nairobi water',
          'gas',
          'electricity'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_rent',
        name: 'Rent & Housing',
        kind: CategoryKind.expense,
        iconCode: Icons.home_rounded.codePoint,
        colorValue: 0xFF8B5CF6,
        keywords: ['rent', 'landlord', 'housing', 'apartment', 'service charge'],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_airtime',
        name: 'Airtime & Internet',
        kind: CategoryKind.expense,
        iconCode: Icons.wifi_rounded.codePoint,
        colorValue: 0xFF06B6D4,
        keywords: [
          'safaricom',
          'airtime',
          'bundles',
          'zuku',
          'faiba',
          'airtel',
          'telkom',
          'internet',
          'wifi'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_health',
        name: 'Health & Pharmacy',
        kind: CategoryKind.expense,
        iconCode: Icons.local_hospital_rounded.codePoint,
        colorValue: 0xFFEF4444,
        keywords: [
          'pharmacy',
          'chemist',
          'goodlife',
          'hospital',
          'clinic',
          'aar',
          'nhif',
          'sha',
          'dental'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_shopping',
        name: 'Shopping & Lifestyle',
        kind: CategoryKind.expense,
        iconCode: Icons.shopping_bag_rounded.codePoint,
        colorValue: 0xFFEC4899,
        keywords: ['jumia', 'kilimall', 'lc waikiki', 'bata', 'cloth', 'amazon'],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_entertainment',
        name: 'Subscriptions & Fun',
        kind: CategoryKind.expense,
        iconCode: Icons.movie_rounded.codePoint,
        colorValue: 0xFF6366F1,
        keywords: [
          'netflix',
          'spotify',
          'showmax',
          'dstv',
          'gotv',
          'cinema',
          'youtube'
        ],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_fees',
        name: 'Transfers & Fees',
        kind: CategoryKind.expense,
        iconCode: Icons.swap_horiz_rounded.codePoint,
        colorValue: 0xFF64748B,
        keywords: ['withdraw', 'agent', 'charge', 'fee', 'send money'],
        isDefault: true,
      ),
      _loansCategory(),
      FinanceCategory(
        id: 'cat_salary',
        name: 'Salary & Income',
        kind: CategoryKind.income,
        iconCode: Icons.work_rounded.codePoint,
        colorValue: 0xFF16A34A,
        keywords: ['salary', 'payroll', 'stipend', 'retainer', 'dividend'],
        isDefault: true,
      ),
      FinanceCategory(
        id: 'cat_side_income',
        name: 'Freelance & M-Pesa In',
        kind: CategoryKind.income,
        iconCode: Icons.trending_up_rounded.codePoint,
        colorValue: 0xFF0D9488,
        keywords: ['received', 'freelance', 'client', 'refund', 'cashback', 'gift'],
        isDefault: true,
      ),
    ];

    for (final c in categories) {
      await db.insert('categories', c.toMap());
    }

    final rules = [
      const SmsRule(
        id: 'rule_kplc',
        name: 'Kenya Power Tokens',
        senderPattern: 'MPESA',
        bodyKeyword: 'KPLC',
        matchType: TransactionType.expense,
        categoryId: 'cat_utilities',
        walletId: 'wallet_mpesa',
        autoApprove: true,
        priority: 1,
      ),
      const SmsRule(
        id: 'rule_naivas',
        name: 'Naivas / Quickmart Groceries',
        senderPattern: 'MPESA',
        bodyKeyword: 'NAIVAS',
        matchType: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_mpesa',
        autoApprove: true,
        priority: 2,
      ),
      const SmsRule(
        id: 'rule_safaricom',
        name: 'Safaricom Airtime & Data',
        senderPattern: 'MPESA',
        bodyKeyword: 'airtime',
        matchType: TransactionType.expense,
        categoryId: 'cat_airtime',
        walletId: 'wallet_mpesa',
        autoApprove: true,
        priority: 3,
      ),
      const SmsRule(
        id: 'rule_zuku',
        name: 'Zuku / Faiba Home WiFi',
        senderPattern: '',
        bodyKeyword: 'ZUKU',
        matchType: TransactionType.expense,
        categoryId: 'cat_airtime',
        walletId: 'wallet_mpesa',
        autoApprove: true,
        priority: 4,
      ),
      const SmsRule(
        id: 'rule_mpesa_in',
        name: 'M-Pesa Received (Minor Income)',
        senderPattern: 'MPESA',
        bodyKeyword: 'You have received',
        matchType: TransactionType.income,
        categoryId: 'cat_side_income',
        walletId: 'wallet_mpesa',
        autoApprove: true,
        priority: 8,
      ),
    ];

    for (final r in rules) {
      await db.insert('sms_rules', r.toMap());
    }

    await db.insert('app_settings', {'key': 'currency', 'value': 'KES'});
    await db.insert('app_settings', {'key': 'sms_monitor_enabled', 'value': '1'});
    await db.insert('app_settings', {'key': 'auto_allocate_sms', 'value': '1'});
    await db.insert('app_settings', {'key': 'demo_data_loaded', 'value': '1'});
  }

  Future<void> _seedDemoDataset(sqflite.Database db) async {
    final now = DateTime.now();
    DateTime daysAgo(int d, [int hour = 13]) {
      final dt = now.subtract(Duration(days: d));
      return DateTime(dt.year, dt.month, dt.day, hour, 20);
    }

    DateTime monthsAgo(int m, int day) {
      final target = DateTime(now.year, now.month - m, day, 11, 0);
      return target;
    }

    final sampleTx = <TransactionItem>[
      TransactionItem(
        id: 'tx_demo_1',
        title: 'Naivas Supermarket',
        amount: 3850,
        fee: 0,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_mpesa',
        date: daysAgo(0, 11),
        merchant: 'Naivas Supermarket - Kilimani',
        referenceCode: 'UL19K8M2PQ',
        rawSms:
            'UL19K8M2PQ Confirmed. Ksh3,850.00 paid to NAIVAS SUPERMARKET. on 01/12/26 at 11:20 AM. New M-PESA balance is Ksh28,450.00.',
        source: TransactionSource.smsAuto,
        createdAt: daysAgo(0, 11),
      ),
      TransactionItem(
        id: 'tx_demo_2',
        title: 'Uber Ride - Westlands',
        amount: 680,
        type: TransactionType.expense,
        categoryId: 'cat_transport',
        walletId: 'wallet_card',
        date: daysAgo(0, 9),
        merchant: 'Uber Kenya',
        source: TransactionSource.manual,
        createdAt: daysAgo(0, 9),
      ),
      TransactionItem(
        id: 'tx_demo_3',
        title: 'KPLC Prepaid Tokens',
        amount: 2500,
        fee: 23,
        type: TransactionType.expense,
        categoryId: 'cat_utilities',
        walletId: 'wallet_mpesa',
        date: daysAgo(1, 18),
        merchant: 'KPLC PREPAID',
        referenceCode: 'UL08F3W9NZ',
        rawSms:
            'UL08F3W9NZ Confirmed. Ksh2,500.00 sent to KPLC PREPAID for account 37109281722. Transaction cost, Ksh23.00.',
        source: TransactionSource.smsAuto,
        createdAt: daysAgo(1, 18),
      ),
      TransactionItem(
        id: 'tx_demo_4',
        title: 'Java House Coffee & Lunch',
        amount: 1450,
        type: TransactionType.expense,
        categoryId: 'cat_dining',
        walletId: 'wallet_mpesa',
        date: daysAgo(2, 13),
        merchant: 'Java House',
        source: TransactionSource.manual,
        createdAt: daysAgo(2, 13),
      ),
      TransactionItem(
        id: 'tx_demo_5',
        title: 'Client M-Pesa Transfer',
        amount: 6500,
        type: TransactionType.income,
        categoryId: 'cat_side_income',
        walletId: 'wallet_mpesa',
        date: daysAgo(2, 16),
        merchant: 'Brian Ochieng',
        referenceCode: 'UL07P4R1XC',
        source: TransactionSource.smsAuto,
        isMinorIncome: true,
        createdAt: daysAgo(2, 16),
      ),
      TransactionItem(
        id: 'tx_demo_6',
        title: 'Monthly Salary Deposit',
        amount: 145000,
        type: TransactionType.income,
        categoryId: 'cat_salary',
        walletId: 'wallet_equity',
        date: daysAgo(4, 9),
        merchant: 'Employer Payroll',
        source: TransactionSource.manual,
        createdAt: daysAgo(4, 9),
      ),
      TransactionItem(
        id: 'tx_demo_7',
        title: 'Apartment Rent',
        amount: 38000,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        walletId: 'wallet_equity',
        date: daysAgo(4, 10),
        merchant: 'Oakridge Properties',
        source: TransactionSource.billPayment,
        createdAt: daysAgo(4, 10),
      ),
      TransactionItem(
        id: 'tx_demo_8',
        title: 'TotalEnergies Fuel',
        amount: 4200,
        type: TransactionType.expense,
        categoryId: 'cat_transport',
        walletId: 'wallet_card',
        date: daysAgo(5, 17),
        merchant: 'TotalEnergies',
        source: TransactionSource.manual,
        createdAt: daysAgo(5, 17),
      ),
      TransactionItem(
        id: 'tx_demo_9',
        title: 'Quickmart Fresh Produce',
        amount: 2190,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_mpesa',
        date: daysAgo(6, 19),
        merchant: 'Quickmart',
        source: TransactionSource.smsAuto,
        createdAt: daysAgo(6, 19),
      ),
      TransactionItem(
        id: 'tx_demo_10',
        title: 'Goodlife Pharmacy',
        amount: 1650,
        type: TransactionType.expense,
        categoryId: 'cat_health',
        walletId: 'wallet_mpesa',
        date: daysAgo(8, 15),
        merchant: 'Goodlife Pharmacy',
        source: TransactionSource.manual,
        createdAt: daysAgo(8, 15),
      ),
      TransactionItem(
        id: 'tx_demo_11',
        title: 'Zuku Fiber Internet',
        amount: 4500,
        type: TransactionType.expense,
        categoryId: 'cat_airtime',
        walletId: 'wallet_mpesa',
        date: daysAgo(10, 12),
        merchant: 'Zuku Fiber',
        source: TransactionSource.billPayment,
        createdAt: daysAgo(10, 12),
      ),
      TransactionItem(
        id: 'tx_demo_12',
        title: 'Carrefour Bulk Shopping',
        amount: 7400,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_card',
        date: daysAgo(12, 14),
        merchant: 'Carrefour',
        source: TransactionSource.manual,
        createdAt: daysAgo(12, 14),
      ),
      // Prior months for rich Monthly & Yearly analytics
      TransactionItem(
        id: 'tx_demo_m1_sal',
        title: 'Monthly Salary Deposit',
        amount: 145000,
        type: TransactionType.income,
        categoryId: 'cat_salary',
        walletId: 'wallet_equity',
        date: monthsAgo(1, 26),
        source: TransactionSource.manual,
        createdAt: monthsAgo(1, 26),
      ),
      TransactionItem(
        id: 'tx_demo_m1_rent',
        title: 'Apartment Rent',
        amount: 38000,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        walletId: 'wallet_equity',
        date: monthsAgo(1, 27),
        source: TransactionSource.billPayment,
        createdAt: monthsAgo(1, 27),
      ),
      TransactionItem(
        id: 'tx_demo_m1_groc',
        title: 'Monthly Groceries',
        amount: 18400,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_mpesa',
        date: monthsAgo(1, 15),
        source: TransactionSource.smsAuto,
        createdAt: monthsAgo(1, 15),
      ),
      TransactionItem(
        id: 'tx_demo_m1_trans',
        title: 'Fuel & Commute',
        amount: 11200,
        type: TransactionType.expense,
        categoryId: 'cat_transport',
        walletId: 'wallet_card',
        date: monthsAgo(1, 19),
        source: TransactionSource.manual,
        createdAt: monthsAgo(1, 19),
      ),
      TransactionItem(
        id: 'tx_demo_m2_sal',
        title: 'Monthly Salary Deposit',
        amount: 142000,
        type: TransactionType.income,
        categoryId: 'cat_salary',
        walletId: 'wallet_equity',
        date: monthsAgo(2, 26),
        source: TransactionSource.manual,
        createdAt: monthsAgo(2, 26),
      ),
      TransactionItem(
        id: 'tx_demo_m2_exp',
        title: 'Rent & Utilities Bundle',
        amount: 43800,
        type: TransactionType.expense,
        categoryId: 'cat_rent',
        walletId: 'wallet_equity',
        date: monthsAgo(2, 27),
        source: TransactionSource.billPayment,
        createdAt: monthsAgo(2, 27),
      ),
      TransactionItem(
        id: 'tx_demo_m2_groc',
        title: 'Supermarket & Dining',
        amount: 21500,
        type: TransactionType.expense,
        categoryId: 'cat_groceries',
        walletId: 'wallet_mpesa',
        date: monthsAgo(2, 12),
        source: TransactionSource.manual,
        createdAt: monthsAgo(2, 12),
      ),
      TransactionItem(
        id: 'tx_demo_y1_sal',
        title: 'Prior Year Consulting Bonus',
        amount: 240000,
        type: TransactionType.income,
        categoryId: 'cat_salary',
        walletId: 'wallet_equity',
        date: DateTime(now.year - 1, 10, 15),
        source: TransactionSource.manual,
        createdAt: DateTime(now.year - 1, 10, 15),
      ),
      TransactionItem(
        id: 'tx_demo_y1_exp',
        title: 'Prior Year Travel & Living',
        amount: 132000,
        type: TransactionType.expense,
        categoryId: 'cat_shopping',
        walletId: 'wallet_card',
        date: DateTime(now.year - 1, 10, 20),
        source: TransactionSource.manual,
        createdAt: DateTime(now.year - 1, 10, 20),
      ),
    ];

    for (final tx in sampleTx) {
      await db.insert('transactions', tx.toMap());
    }

    final budgets = [
      Budget(
        id: 'bgt_overall',
        categoryId: null,
        name: 'Monthly Spending Cap',
        limitAmount: 95000,
        year: now.year,
        month: now.month,
      ),
      Budget(
        id: 'bgt_groceries',
        categoryId: 'cat_groceries',
        name: 'Groceries & Market',
        limitAmount: 22000,
        year: now.year,
        month: now.month,
      ),
      Budget(
        id: 'bgt_dining',
        categoryId: 'cat_dining',
        name: 'Dining & Coffee',
        limitAmount: 8000,
        year: now.year,
        month: now.month,
      ),
      Budget(
        id: 'bgt_transport',
        categoryId: 'cat_transport',
        name: 'Transport & Fuel',
        limitAmount: 14000,
        year: now.year,
        month: now.month,
      ),
    ];
    for (final b in budgets) {
      await db.insert('budgets', b.toMap());
    }

    final bills = [
      BillReminder(
        id: 'bill_zuku',
        title: 'Zuku Fiber Internet',
        amount: 4500,
        categoryId: 'cat_airtime',
        walletId: 'wallet_mpesa',
        dueDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 2)),
        frequency: BillFrequency.monthly,
        paybillOrAccount: 'Paybill 320320 • Acct 441022',
      ),
      BillReminder(
        id: 'bill_kplc',
        title: 'KPLC Electricity Tokens',
        amount: 3000,
        categoryId: 'cat_utilities',
        walletId: 'wallet_mpesa',
        dueDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 5)),
        frequency: BillFrequency.monthly,
        paybillOrAccount: 'Paybill 888880 • Meter 37109281722',
      ),
      BillReminder(
        id: 'bill_netflix',
        title: 'Netflix & Spotify Duo',
        amount: 1850,
        categoryId: 'cat_entertainment',
        walletId: 'wallet_card',
        dueDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 9)),
        frequency: BillFrequency.monthly,
        paybillOrAccount: 'Visa •••• 9104',
      ),
      BillReminder(
        id: 'bill_rent',
        title: 'Apartment Rent',
        amount: 38000,
        categoryId: 'cat_rent',
        walletId: 'wallet_equity',
        dueDate: DateTime(now.year, now.month + 1, 5),
        frequency: BillFrequency.monthly,
        isPaid: false,
        lastPaidDate: daysAgo(4),
        paybillOrAccount: 'Equity PesaLink',
      ),
    ];
    for (final bill in bills) {
      await db.insert('bills', bill.toMap());
    }

    final goals = [
      SavingsGoal(
        id: 'goal_emergency',
        name: 'Emergency Cushion (6 mo)',
        targetAmount: 300000,
        currentAmount: 145000,
        targetDate: DateTime(now.year + 1, 6, 1),
        walletId: 'wallet_equity',
        colorValue: 0xFF059669,
        iconCode: Icons.shield_rounded.codePoint,
        note: 'High-yield savings reserve',
        createdAt: now,
      ),
      SavingsGoal(
        id: 'goal_coast',
        name: 'Diani Coastal Getaway',
        targetAmount: 65000,
        currentAmount: 42500,
        targetDate: DateTime(now.year + 1, 2, 15),
        walletId: 'wallet_mpesa',
        colorValue: 0xFF0284C7,
        iconCode: Icons.flight_takeoff_rounded.codePoint,
        note: 'SGR + resort weekend',
        createdAt: now,
      ),
    ];
    for (final g in goals) {
      await db.insert('savings_goals', g.toMap());
    }

    final smsSamples = [
      SmsInboxItem(
        id: 'sms_demo_1',
        platformMessageId: 'demo_ul19k8m2pq',
        sender: 'MPESA',
        body:
            'UL19K8M2PQ Confirmed. Ksh3,850.00 paid to NAIVAS SUPERMARKET. on 01/12/26 at 11:20 AM. New M-PESA balance is Ksh28,450.00. Transaction cost, Ksh0.00.',
        receivedAt: daysAgo(0, 11),
        parsedType: TransactionType.expense,
        parsedAmount: 3850,
        parsedFee: 0,
        parsedMerchant: 'NAIVAS SUPERMARKET',
        parsedReference: 'UL19K8M2PQ',
        parsedBalanceAfter: 28450,
        suggestedCategoryId: 'cat_groceries',
        suggestedWalletId: 'wallet_mpesa',
        confidence: 0.96,
        status: SmsAllocationStatus.autoAllocated,
        linkedTransactionId: 'tx_demo_1',
        matchedRuleName: 'Naivas / Quickmart Groceries',
      ),
      SmsInboxItem(
        id: 'sms_demo_2',
        platformMessageId: 'demo_pending_1',
        sender: 'EQUITY',
        body:
            'Confirmed. KES 2,350.00 debited from Acc 4821 for POS purchase at ARTCAFFE WESTGATE. Ref EQ992817. Avail Bal KES 140,450.00.',
        receivedAt: daysAgo(0, 14),
        parsedType: TransactionType.expense,
        parsedAmount: 2350,
        parsedFee: 0,
        parsedMerchant: 'ARTCAFFE WESTGATE',
        parsedReference: 'EQ992817',
        parsedBalanceAfter: 140450,
        suggestedCategoryId: 'cat_dining',
        suggestedWalletId: 'wallet_equity',
        confidence: 0.86,
        status: SmsAllocationStatus.pendingReview,
      ),
    ];
    for (final s in smsSamples) {
      await db.insert('sms_inbox', s.toMap());
    }

    final sampleLoans = [
      LoanBill(
        id: 'loan_sacco',
        title: 'SACCO Development Loan',
        lender: 'Stima SACCO',
        principalAmount: 120000,
        remainingBalance: 76000,
        installmentAmount: 11000,
        interestRate: 12.0,
        nextDueDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 4)),
        frequency: BillFrequency.monthly,
        walletId: 'wallet_equity',
        categoryId: 'cat_loans',
        note: '12-month development facility',
        createdAt: now,
      ),
      LoanBill(
        id: 'loan_kcb_mpesa',
        title: 'KCB M-Pesa Short Loan',
        lender: 'KCB M-Pesa',
        principalAmount: 15000,
        remainingBalance: 6500,
        installmentAmount: 3250,
        interestRate: 8.6,
        nextDueDate: DateTime(now.year, now.month, now.day).add(const Duration(days: 7)),
        frequency: BillFrequency.monthly,
        walletId: 'wallet_mpesa',
        categoryId: 'cat_loans',
        createdAt: now,
      ),
    ];
    for (final loan in sampleLoans) {
      await db.insert('loans', loan.toMap());
    }
  }

  Future<void> clearDemoAndUserTransactions() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('budgets');
      await txn.delete('bills');
      await txn.delete('loans');
      await txn.delete('savings_goals');
      await txn.delete('sms_inbox');
      await txn.update('wallets', {'balance': 0.0});
      await txn.insert(
        'app_settings',
        {'key': 'demo_data_loaded', 'value': '0'},
        conflictAlgorithm: sqflite.ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
