import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zentra/data/services/sms_parser_service.dart';
import 'package:zentra/domain/models/account_wallet.dart';
import 'package:zentra/domain/models/category.dart';
import 'package:zentra/domain/models/sms_inbox_item.dart';
import 'package:zentra/domain/models/sms_rule.dart';
import 'package:zentra/domain/models/transaction_item.dart';

void main() {
  const parser = SmsParserService();
  final now = DateTime(2026, 12, 1, 14, 30);

  final wallets = [
    AccountWallet(
      id: 'wallet_mpesa',
      name: 'M-Pesa',
      type: WalletType.mobileMoney,
      balance: 20000,
      colorValue: 0xFF059669,
      iconCode: Icons.phone_android_rounded.codePoint,
      isDefault: true,
      createdAt: now,
    ),
    AccountWallet(
      id: 'wallet_equity',
      name: 'Equity Bank',
      type: WalletType.bank,
      balance: 100000,
      colorValue: 0xFF4F46E5,
      iconCode: Icons.account_balance_rounded.codePoint,
      createdAt: now,
    ),
  ];

  final categories = [
    FinanceCategory(
      id: 'cat_utilities',
      name: 'Utilities & Power',
      kind: CategoryKind.expense,
      iconCode: Icons.bolt_rounded.codePoint,
      colorValue: 0xFFEAB308,
      keywords: const ['kplc', 'kenya power', 'water'],
    ),
    FinanceCategory(
      id: 'cat_groceries',
      name: 'Groceries & Market',
      kind: CategoryKind.expense,
      iconCode: Icons.shopping_basket_rounded.codePoint,
      colorValue: 0xFF10B981,
      keywords: const ['naivas', 'carrefour', 'quickmart'],
    ),
    FinanceCategory(
      id: 'cat_fees',
      name: 'Transfers & Fees',
      kind: CategoryKind.expense,
      iconCode: Icons.swap_horiz_rounded.codePoint,
      colorValue: 0xFF64748B,
      keywords: const ['withdraw', 'fee'],
    ),
    FinanceCategory(
      id: 'cat_side_income',
      name: 'Freelance & M-Pesa In',
      kind: CategoryKind.income,
      iconCode: Icons.trending_up_rounded.codePoint,
      colorValue: 0xFF0D9488,
      keywords: const ['received', 'refund'],
    ),
  ];

  final rules = [
    const SmsRule(
      id: 'rule_kplc',
      name: 'KPLC Tokens',
      senderPattern: 'MPESA',
      bodyKeyword: 'KPLC',
      matchType: TransactionType.expense,
      categoryId: 'cat_utilities',
      walletId: 'wallet_mpesa',
      autoApprove: true,
      priority: 1,
    ),
  ];

  group('SmsParserService', () {
    test('parses M-Pesa Paybill KPLC expense with fee and reference', () {
      final outcome = parser.parse(
        message: RawSmsMessage(
          sender: 'MPESA',
          body:
              'UK82L9P1QM Confirmed. Ksh1,850.00 sent to KPLC PREPAID for account 37109281722 on 01/12/26 at 2:10 PM. New M-PESA balance is Ksh26,577.00. Transaction cost, Ksh23.00.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
      );

      expect(outcome, isNotNull);
      expect(outcome!.shouldAutoAllocate, isTrue);
      expect(outcome.item.parsedType, TransactionType.expense);
      expect(outcome.item.parsedAmount, 1850.0);
      expect(outcome.item.parsedFee, 23.0);
      expect(outcome.item.parsedBalanceAfter, 26577.0);
      expect(outcome.item.parsedReference, 'UK82L9P1QM');
      expect(outcome.item.suggestedCategoryId, 'cat_utilities');
      expect(outcome.item.suggestedWalletId, 'wallet_mpesa');
      expect(outcome.item.status, SmsAllocationStatus.autoAllocated);
    });

    test('parses M-Pesa incoming transfer as minor income', () {
      final outcome = parser.parse(
        message: RawSmsMessage(
          sender: 'MPESA',
          body:
              'UK82Q1W5BN Confirmed. You have received Ksh3,200.00 from JANE WANJIKU 0722110099 on 01/12/26 at 4:15 PM. New M-PESA balance is Ksh27,347.00.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
      );

      expect(outcome, isNotNull);
      expect(outcome!.item.parsedType, TransactionType.income);
      expect(outcome.item.isMinorIncome, isTrue);
      expect(outcome.item.parsedAmount, 3200.0);
      expect(outcome.item.parsedMerchant, 'JANE WANJIKU');
      expect(outcome.item.suggestedCategoryId, 'cat_side_income');
    });

    test('parses Equity Bank debit alert to Equity wallet', () {
      final outcome = parser.parse(
        message: RawSmsMessage(
          sender: 'EQUITY',
          body:
              'Confirmed. KES 2,350.00 debited from Acc 4821 for POS purchase at NAIVAS WESTGATE. Ref EQ992817. Avail Bal KES 140,450.00.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
      );

      expect(outcome, isNotNull);
      expect(outcome!.item.parsedType, TransactionType.expense);
      expect(outcome.item.parsedAmount, 2350.0);
      expect(outcome.item.parsedReference, 'EQ992817');
      expect(outcome.item.suggestedWalletId, 'wallet_equity');
      expect(outcome.item.suggestedCategoryId, 'cat_groceries');
    });

    test('ignores OTP and failed transaction SMS', () {
      final otp = parser.parse(
        message: RawSmsMessage(
          sender: 'EQUITY',
          body: 'Your OTP verification code is 492011 for KES 5,000.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
      );
      final failed = parser.parse(
        message: RawSmsMessage(
          sender: 'MPESA',
          body: 'Failed. Insufficient funds to pay Ksh1,200.00 to NAIVAS.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
      );

      expect(otp, isNull);
      expect(failed, isNull);
    });

    test('parses Kshs format and queues for review when autoAllocate is off', () {
      final outcome = parser.parse(
        message: RawSmsMessage(
          sender: 'KCB',
          body:
              'Confirmed. Kshs 1,500.00 paid to JAVA HOUSE on 01/12/26. Ref KCB99281. Avail Bal Kshs 12,400.00.',
          receivedAt: now,
        ),
        rules: rules,
        categories: categories,
        wallets: wallets,
        globalAutoAllocate: false,
      );

      expect(outcome, isNotNull);
      expect(outcome!.shouldAutoAllocate, isFalse);
      expect(outcome.item.parsedAmount, 1500.0);
      expect(outcome.item.parsedBalanceAfter, 12400.0);
      expect(outcome.item.status, SmsAllocationStatus.pendingReview);
    });
  });
}
