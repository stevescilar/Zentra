import '../../domain/id_generator.dart';
import '../../domain/models/account_wallet.dart';
import '../../domain/models/category.dart';
import '../../domain/models/sms_inbox_item.dart';
import '../../domain/models/sms_rule.dart';
import '../../domain/models/transaction_item.dart';

class RawSmsMessage {
  const RawSmsMessage({
    this.platformMessageId,
    required this.sender,
    required this.body,
    required this.receivedAt,
  });

  final String? platformMessageId;
  final String sender;
  final String body;
  final DateTime receivedAt;
}

class SmsParseOutcome {
  const SmsParseOutcome({
    required this.item,
    required this.shouldAutoAllocate,
  });

  final SmsInboxItem item;
  final bool shouldAutoAllocate;
}

class SmsParserService {
  const SmsParserService();

  static final RegExp _mpesaCodeRegex = RegExp(
    r'\b([A-Z0-9]{10})\s+Confirmed\b',
    caseSensitive: false,
  );

  static final RegExp _refRegex = RegExp(
    r'(?:Ref(?:erence)?[:.\s#]+)([A-Z0-9-]{5,18})',
    caseSensitive: false,
  );

  static final RegExp _feeRegex = RegExp(
    r'(?:Transaction cost|Fee|Charge(?:s)?)\s*[,:]?\s*(?:of\s*)?(?:Kshs?|KES|Shs?|USD|EUR|GBP|INR)?\s*\.?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _balanceRegex = RegExp(
    r'(?:New\s+(?:M-?PESA\s+)?balance(?:\s+is)?|Avail(?:able)?\s+Bal(?:ance)?(?:\s+is)?|Bal(?:ance)?[:\s]+is)\s*[:.]?\s*(?:Kshs?|KES|Shs?|USD|EUR|GBP|INR)?\s*\.?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _amountRegex = RegExp(
    r'(?:Kshs?|KES|Shs?|USD|EUR|GBP|INR)\s*\.?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static const List<String> _ignoreKeywords = [
    'otp',
    'one time password',
    'verification code',
    'pin is',
    'insufficient funds',
    'failed',
    'could not be completed',
    'balance enquiry',
    'mini statement',
    'promotional',
    'unsubscribe',
  ];

  static const List<String> _expenseKeywords = [
    'paid to',
    'sent to',
    'you bought',
    'bought',
    'withdraw',
    'withdrawn',
    'debited',
    'debit',
    'purchase',
    'pos ',
    'spent',
    'charged',
    'paybill',
    'till ',
    'airtime',
    'fuliza',
    'payment of',
    'transferred to',
  ];

  static const List<String> _incomeKeywords = [
    'you have received',
    'received ksh',
    'received kes',
    'credited',
    'credit alert',
    'deposited',
    'salary',
    'reversal',
    'refund',
  ];

  /// Attempts to parse an SMS into a financial transaction candidate.
  /// Returns `null` if the SMS is non-transactional (OTP, promo, failed, etc.).
  SmsParseOutcome? parse({
    required RawSmsMessage message,
    required List<SmsRule> rules,
    required List<FinanceCategory> categories,
    required List<AccountWallet> wallets,
    bool globalAutoAllocate = true,
  }) {
    final body = message.body.trim();
    if (body.isEmpty) return null;
    final lower = body.toLowerCase();

    for (final ignore in _ignoreKeywords) {
      if (lower.contains(ignore)) {
        return null;
      }
    }

    // Extract primary amount while stripping fee & balance clauses first.
    final cleanedForAmount = body
        .replaceAll(_feeRegex, ' ')
        .replaceAll(_balanceRegex, ' ');

    final amountMatch = _amountRegex.firstMatch(cleanedForAmount) ??
        _amountRegex.firstMatch(body);
    if (amountMatch == null) return null;

    final parsedAmount = _parseNumber(amountMatch.group(1));
    if (parsedAmount == null || parsedAmount <= 0) return null;

    final feeMatch = _feeRegex.firstMatch(body);
    final parsedFee = feeMatch != null ? (_parseNumber(feeMatch.group(1)) ?? 0.0) : 0.0;

    final balMatch = _balanceRegex.firstMatch(body);
    final parsedBalanceAfter =
        balMatch != null ? _parseNumber(balMatch.group(1)) : null;

    final mpesaMatch = _mpesaCodeRegex.firstMatch(body);
    final refMatch = _refRegex.firstMatch(body);
    final parsedReference = mpesaMatch?.group(1)?.toUpperCase() ??
        refMatch?.group(1)?.toUpperCase();

    // Determine transaction direction (expense-biased; income is minor/explicit).
    final hasExpenseSignal = _expenseKeywords.any(lower.contains);
    final hasIncomeSignal = _incomeKeywords.any(lower.contains);

    if (!hasExpenseSignal && !hasIncomeSignal) {
      // Must look like a confirmed financial alert to avoid false positives.
      if (!lower.contains('confirmed') && !lower.contains('txn')) {
        return null;
      }
    }

    TransactionType parsedType;
    if (hasIncomeSignal && !hasExpenseSignal) {
      parsedType = TransactionType.income;
    } else {
      parsedType = TransactionType.expense;
    }

    final merchant = _extractMerchant(body, message.sender, parsedType);

    // Check custom user rules ordered by priority.
    final sortedRules = List<SmsRule>.from(rules)
      ..sort((a, b) => a.priority.compareTo(b.priority));

    SmsRule? matchedRule;
    for (final rule in sortedRules) {
      if (rule.matches(message.sender, body)) {
        matchedRule = rule;
        break;
      }
    }

    if (matchedRule != null) {
      parsedType = matchedRule.matchType;
    }

    final walletId = matchedRule != null &&
            wallets.any((w) => w.id == matchedRule!.walletId)
        ? matchedRule.walletId
        : _inferWalletId(message.sender, body, wallets);

    final categoryResolution = matchedRule != null &&
            categories.any((c) => c.id == matchedRule!.categoryId)
        ? (categoryId: matchedRule.categoryId, confidence: 0.96)
        : _inferCategoryId(
            sender: message.sender,
            body: body,
            merchant: merchant,
            type: parsedType,
            categories: categories,
          );

    double confidence = categoryResolution.confidence;
    if (parsedReference != null) confidence = (confidence + 0.06).clamp(0.0, 0.99);
    if (hasExpenseSignal || hasIncomeSignal) {
      confidence = (confidence + 0.04).clamp(0.0, 0.99);
    }

    final bool isMinorIncome = parsedType == TransactionType.income &&
        !lower.contains('salary') &&
        !lower.contains('payroll');

    final bool shouldAutoAllocate = globalAutoAllocate &&
        ((matchedRule != null && matchedRule.autoApprove) ||
            confidence >= 0.85);

    final item = SmsInboxItem(
      id: IdGenerator.next('sms'),
      platformMessageId: message.platformMessageId,
      sender: message.sender.isEmpty ? 'SMS' : message.sender,
      body: body,
      receivedAt: message.receivedAt,
      parsedType: parsedType,
      parsedAmount: parsedAmount,
      parsedFee: parsedFee,
      parsedMerchant: merchant,
      parsedReference: parsedReference,
      parsedBalanceAfter: parsedBalanceAfter,
      suggestedCategoryId: categoryResolution.categoryId,
      suggestedWalletId: walletId,
      confidence: confidence,
      status: shouldAutoAllocate
          ? SmsAllocationStatus.autoAllocated
          : SmsAllocationStatus.pendingReview,
      matchedRuleName: matchedRule?.name,
      isMinorIncome: isMinorIncome,
    );

    return SmsParseOutcome(
      item: item,
      shouldAutoAllocate: shouldAutoAllocate,
    );
  }

  double? _parseNumber(String? raw) {
    if (raw == null) return null;
    return double.tryParse(raw.replaceAll(',', '').trim());
  }

  String _extractMerchant(String body, String sender, TransactionType type) {
    final patterns = <RegExp>[
      RegExp(
        r'(?:paid to|sent to|transferred to)\s+([A-Za-z0-9 &._/-]{2,42}?)(?:\s+(?:on|for\s+account|07\d+|01\d+|\+254|via|\.))',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:received\s+(?:Kshs?|KES|Shs?)?[\d,.]+\s+from)\s+([A-Za-z0-9 &._/-]{2,42}?)(?:\s+(?:on|07\d+|01\d+|\+254|\.))',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:purchase at|spent at|at)\s+([A-Za-z0-9 &._/-]{2,42}?)(?:\.|,|on\s+\d|Ref)',
        caseSensitive: false,
      ),
      RegExp(
        r'withdraw\s+(?:Kshs?|KES|Shs?)?[\d,.]+\s+from\s+([A-Za-z0-9 &._/-]{2,42}?)(?:\s+on|\.)',
        caseSensitive: false,
      ),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      final value = match?.group(1)?.trim();
      if (value != null && value.length >= 2) {
        return value;
      }
    }

    if (body.toLowerCase().contains('airtime')) {
      return 'Safaricom Airtime';
    }
    if (type == TransactionType.income) {
      return sender.isEmpty ? 'Incoming Transfer' : '$sender Credit';
    }
    return sender.isEmpty ? 'SMS Expense' : '$sender Payment';
  }

  String _inferWalletId(
    String sender,
    String body,
    List<AccountWallet> wallets,
  ) {
    if (wallets.isEmpty) return 'wallet_mpesa';
    final combined = '${sender.toLowerCase()} ${body.toLowerCase()}';

    AccountWallet? findBy(bool Function(AccountWallet w) test) {
      for (final w in wallets) {
        if (test(w)) return w;
      }
      return null;
    }

    if (combined.contains('mpesa') || combined.contains('m-pesa')) {
      final w = findBy(
        (w) => w.type == WalletType.mobileMoney || w.name.toLowerCase().contains('mpesa'),
      );
      if (w != null) return w.id;
    }
    if (combined.contains('equity') || combined.contains('eazzy')) {
      final w = findBy((w) => w.name.toLowerCase().contains('equity'));
      if (w != null) return w.id;
    }
    if (combined.contains('visa') ||
        combined.contains('mastercard') ||
        combined.contains('pos purchase')) {
      final w = findBy((w) => w.type == WalletType.card);
      if (w != null) return w.id;
    }
    if (combined.contains('bank') ||
        combined.contains('kcb') ||
        combined.contains('ncba') ||
        combined.contains('co-op')) {
      final w = findBy((w) => w.type == WalletType.bank);
      if (w != null) return w.id;
    }

    return wallets
        .firstWhere((w) => w.isDefault, orElse: () => wallets.first)
        .id;
  }

  ({String categoryId, double confidence}) _inferCategoryId({
    required String sender,
    required String body,
    required String merchant,
    required TransactionType type,
    required List<FinanceCategory> categories,
  }) {
    final targetKind = type == TransactionType.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final pool = categories.where((c) => c.kind == targetKind).toList();
    if (pool.isEmpty) {
      return (
        categoryId: categories.isNotEmpty ? categories.first.id : 'cat_fees',
        confidence: 0.65,
      );
    }

    final haystack = '${sender.toLowerCase()} ${merchant.toLowerCase()} ${body.toLowerCase()}';
    for (final cat in pool) {
      for (final kw in cat.keywords) {
        if (kw.isNotEmpty && haystack.contains(kw.toLowerCase())) {
          return (categoryId: cat.id, confidence: 0.88);
        }
      }
    }

    // Fallback category
    final fallback = pool.firstWhere(
      (c) => targetKind == CategoryKind.income
          ? c.id == 'cat_side_income'
          : c.id == 'cat_fees',
      orElse: () => pool.first,
    );
    return (categoryId: fallback.id, confidence: 0.68);
  }
}
