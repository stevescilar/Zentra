enum TransactionType {
  expense('Expense'),
  income('Income'),
  transfer('Transfer');

  const TransactionType(this.label);
  final String label;

  static TransactionType fromStorage(String value) {
    return TransactionType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TransactionType.expense,
    );
  }
}

enum TransactionSource {
  manual('Manual'),
  smsAuto('SMS Auto'),
  smsReview('SMS Approved'),
  billPayment('Bill Paid'),
  goalContribution('Savings Goal');

  const TransactionSource(this.label);
  final String label;

  static TransactionSource fromStorage(String value) {
    return TransactionSource.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TransactionSource.manual,
    );
  }
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.title,
    required this.amount,
    this.fee = 0.0,
    required this.type,
    required this.categoryId,
    required this.walletId,
    this.targetWalletId,
    required this.date,
    this.note,
    this.merchant,
    this.referenceCode,
    this.rawSms,
    this.source = TransactionSource.manual,
    this.isMinorIncome = false,
    required this.createdAt,
  });

  final String id;
  final String title;
  final double amount;
  final double fee;
  final TransactionType type;
  final String categoryId;
  final String walletId;
  final String? targetWalletId;
  final DateTime date;
  final String? note;
  final String? merchant;
  final String? referenceCode;
  final String? rawSms;
  final TransactionSource source;
  final bool isMinorIncome;
  final DateTime createdAt;

  /// Effective cash impact (expenses include transaction fee if present).
  double get effectiveAmount =>
      type == TransactionType.expense ? amount + fee : amount;

  TransactionItem copyWith({
    String? id,
    String? title,
    double? amount,
    double? fee,
    TransactionType? type,
    String? categoryId,
    String? walletId,
    String? targetWalletId,
    DateTime? date,
    String? note,
    String? merchant,
    String? referenceCode,
    String? rawSms,
    TransactionSource? source,
    bool? isMinorIncome,
    DateTime? createdAt,
  }) {
    return TransactionItem(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      fee: fee ?? this.fee,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      targetWalletId: targetWalletId ?? this.targetWalletId,
      date: date ?? this.date,
      note: note ?? this.note,
      merchant: merchant ?? this.merchant,
      referenceCode: referenceCode ?? this.referenceCode,
      rawSms: rawSms ?? this.rawSms,
      source: source ?? this.source,
      isMinorIncome: isMinorIncome ?? this.isMinorIncome,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'fee': fee,
        'type': type.name,
        'category_id': categoryId,
        'wallet_id': walletId,
        'target_wallet_id': targetWalletId,
        'date': date.millisecondsSinceEpoch,
        'note': note,
        'merchant': merchant,
        'reference_code': referenceCode,
        'raw_sms': rawSms,
        'source': source.name,
        'is_minor_income': isMinorIncome ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory TransactionItem.fromMap(Map<String, Object?> map) {
    return TransactionItem(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      fee: (map['fee'] as num?)?.toDouble() ?? 0.0,
      type: TransactionType.fromStorage(map['type'] as String),
      categoryId: map['category_id'] as String,
      walletId: map['wallet_id'] as String,
      targetWalletId: map['target_wallet_id'] as String?,
      date: DateTime.fromMillisecondsSinceEpoch((map['date'] as num).toInt()),
      note: map['note'] as String?,
      merchant: map['merchant'] as String?,
      referenceCode: map['reference_code'] as String?,
      rawSms: map['raw_sms'] as String?,
      source: TransactionSource.fromStorage(
        (map['source'] as String?) ?? 'manual',
      ),
      isMinorIncome: ((map['is_minor_income'] as num?)?.toInt() ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
