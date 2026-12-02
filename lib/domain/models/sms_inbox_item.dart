import 'transaction_item.dart';

enum SmsAllocationStatus {
  pendingReview('Pending Review'),
  autoAllocated('Auto-Allocated'),
  approved('Approved'),
  ignored('Ignored');

  const SmsAllocationStatus(this.label);
  final String label;

  static SmsAllocationStatus fromStorage(String value) {
    return SmsAllocationStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SmsAllocationStatus.pendingReview,
    );
  }
}

class SmsInboxItem {
  const SmsInboxItem({
    required this.id,
    this.platformMessageId,
    required this.sender,
    required this.body,
    required this.receivedAt,
    required this.parsedType,
    required this.parsedAmount,
    this.parsedFee = 0.0,
    required this.parsedMerchant,
    this.parsedReference,
    this.parsedBalanceAfter,
    required this.suggestedCategoryId,
    required this.suggestedWalletId,
    required this.confidence,
    required this.status,
    this.linkedTransactionId,
    this.matchedRuleName,
    this.isMinorIncome = false,
  });

  final String id;
  final String? platformMessageId;
  final String sender;
  final String body;
  final DateTime receivedAt;
  final TransactionType parsedType;
  final double parsedAmount;
  final double parsedFee;
  final String parsedMerchant;
  final String? parsedReference;
  final double? parsedBalanceAfter;
  final String suggestedCategoryId;
  final String suggestedWalletId;
  final double confidence;
  final SmsAllocationStatus status;
  final String? linkedTransactionId;
  final String? matchedRuleName;
  final bool isMinorIncome;

  SmsInboxItem copyWith({
    String? id,
    String? platformMessageId,
    String? sender,
    String? body,
    DateTime? receivedAt,
    TransactionType? parsedType,
    double? parsedAmount,
    double? parsedFee,
    String? parsedMerchant,
    String? parsedReference,
    double? parsedBalanceAfter,
    String? suggestedCategoryId,
    String? suggestedWalletId,
    double? confidence,
    SmsAllocationStatus? status,
    String? linkedTransactionId,
    String? matchedRuleName,
    bool? isMinorIncome,
  }) {
    return SmsInboxItem(
      id: id ?? this.id,
      platformMessageId: platformMessageId ?? this.platformMessageId,
      sender: sender ?? this.sender,
      body: body ?? this.body,
      receivedAt: receivedAt ?? this.receivedAt,
      parsedType: parsedType ?? this.parsedType,
      parsedAmount: parsedAmount ?? this.parsedAmount,
      parsedFee: parsedFee ?? this.parsedFee,
      parsedMerchant: parsedMerchant ?? this.parsedMerchant,
      parsedReference: parsedReference ?? this.parsedReference,
      parsedBalanceAfter: parsedBalanceAfter ?? this.parsedBalanceAfter,
      suggestedCategoryId: suggestedCategoryId ?? this.suggestedCategoryId,
      suggestedWalletId: suggestedWalletId ?? this.suggestedWalletId,
      confidence: confidence ?? this.confidence,
      status: status ?? this.status,
      linkedTransactionId: linkedTransactionId ?? this.linkedTransactionId,
      matchedRuleName: matchedRuleName ?? this.matchedRuleName,
      isMinorIncome: isMinorIncome ?? this.isMinorIncome,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'platform_message_id': platformMessageId,
        'sender': sender,
        'body': body,
        'received_at': receivedAt.millisecondsSinceEpoch,
        'parsed_type': parsedType.name,
        'parsed_amount': parsedAmount,
        'parsed_fee': parsedFee,
        'parsed_merchant': parsedMerchant,
        'parsed_reference': parsedReference,
        'parsed_balance_after': parsedBalanceAfter,
        'suggested_category_id': suggestedCategoryId,
        'suggested_wallet_id': suggestedWalletId,
        'confidence': confidence,
        'status': status.name,
        'linked_transaction_id': linkedTransactionId,
        'matched_rule_name': matchedRuleName,
        'is_minor_income': isMinorIncome ? 1 : 0,
      };

  factory SmsInboxItem.fromMap(Map<String, Object?> map) {
    return SmsInboxItem(
      id: map['id'] as String,
      platformMessageId: map['platform_message_id'] as String?,
      sender: map['sender'] as String,
      body: map['body'] as String,
      receivedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['received_at'] as num).toInt(),
      ),
      parsedType: TransactionType.fromStorage(map['parsed_type'] as String),
      parsedAmount: (map['parsed_amount'] as num).toDouble(),
      parsedFee: (map['parsed_fee'] as num?)?.toDouble() ?? 0.0,
      parsedMerchant: map['parsed_merchant'] as String,
      parsedReference: map['parsed_reference'] as String?,
      parsedBalanceAfter: (map['parsed_balance_after'] as num?)?.toDouble(),
      suggestedCategoryId: map['suggested_category_id'] as String,
      suggestedWalletId: map['suggested_wallet_id'] as String,
      confidence: (map['confidence'] as num).toDouble(),
      status: SmsAllocationStatus.fromStorage(map['status'] as String),
      linkedTransactionId: map['linked_transaction_id'] as String?,
      matchedRuleName: map['matched_rule_name'] as String?,
      isMinorIncome: ((map['is_minor_income'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
