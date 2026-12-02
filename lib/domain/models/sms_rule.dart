import 'transaction_item.dart';

class SmsRule {
  const SmsRule({
    required this.id,
    required this.name,
    this.senderPattern = '',
    required this.bodyKeyword,
    required this.matchType,
    required this.categoryId,
    required this.walletId,
    this.autoApprove = true,
    this.priority = 10,
    this.isEnabled = true,
    this.isLearned = false,
  });

  final String id;
  final String name;
  final String senderPattern;
  final String bodyKeyword;
  final TransactionType matchType;
  final String categoryId;
  final String walletId;
  final bool autoApprove;
  final int priority;
  final bool isEnabled;
  final bool isLearned;

  bool matches(String sender, String body) {
    if (!isEnabled) return false;
    final senderOk = senderPattern.trim().isEmpty ||
        sender.toLowerCase().contains(senderPattern.trim().toLowerCase());
    final bodyOk = bodyKeyword.trim().isEmpty ||
        body.toLowerCase().contains(bodyKeyword.trim().toLowerCase());
    return senderOk && bodyOk;
  }

  SmsRule copyWith({
    String? id,
    String? name,
    String? senderPattern,
    String? bodyKeyword,
    TransactionType? matchType,
    String? categoryId,
    String? walletId,
    bool? autoApprove,
    int? priority,
    bool? isEnabled,
    bool? isLearned,
  }) {
    return SmsRule(
      id: id ?? this.id,
      name: name ?? this.name,
      senderPattern: senderPattern ?? this.senderPattern,
      bodyKeyword: bodyKeyword ?? this.bodyKeyword,
      matchType: matchType ?? this.matchType,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      autoApprove: autoApprove ?? this.autoApprove,
      priority: priority ?? this.priority,
      isEnabled: isEnabled ?? this.isEnabled,
      isLearned: isLearned ?? this.isLearned,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'sender_pattern': senderPattern,
        'body_keyword': bodyKeyword,
        'match_type': matchType.name,
        'category_id': categoryId,
        'wallet_id': walletId,
        'auto_approve': autoApprove ? 1 : 0,
        'priority': priority,
        'is_enabled': isEnabled ? 1 : 0,
        'is_learned': isLearned ? 1 : 0,
      };

  factory SmsRule.fromMap(Map<String, Object?> map) {
    return SmsRule(
      id: map['id'] as String,
      name: map['name'] as String,
      senderPattern: (map['sender_pattern'] as String?) ?? '',
      bodyKeyword: (map['body_keyword'] as String?) ?? '',
      matchType: TransactionType.fromStorage(map['match_type'] as String),
      categoryId: map['category_id'] as String,
      walletId: map['wallet_id'] as String,
      autoApprove: ((map['auto_approve'] as num?)?.toInt() ?? 1) == 1,
      priority: (map['priority'] as num?)?.toInt() ?? 10,
      isEnabled: ((map['is_enabled'] as num?)?.toInt() ?? 1) == 1,
      isLearned: ((map['is_learned'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
