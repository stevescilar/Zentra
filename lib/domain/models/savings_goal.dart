class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.currentAmount,
    this.targetDate,
    required this.walletId,
    required this.colorValue,
    required this.iconCode,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double targetAmount;
  final double currentAmount;
  final DateTime? targetDate;
  final String walletId;
  final int colorValue;
  final int iconCode;
  final String? note;
  final DateTime createdAt;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (currentAmount / targetAmount).clamp(0.0, 1.0);

  double get remaining => (targetAmount - currentAmount).clamp(0.0, double.infinity);

  bool get isCompleted => currentAmount >= targetAmount && targetAmount > 0;

  SavingsGoal copyWith({
    String? id,
    String? name,
    double? targetAmount,
    double? currentAmount,
    DateTime? targetDate,
    String? walletId,
    int? colorValue,
    int? iconCode,
    String? note,
    DateTime? createdAt,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      targetDate: targetDate ?? this.targetDate,
      walletId: walletId ?? this.walletId,
      colorValue: colorValue ?? this.colorValue,
      iconCode: iconCode ?? this.iconCode,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'target_amount': targetAmount,
        'current_amount': currentAmount,
        'target_date': targetDate?.millisecondsSinceEpoch,
        'wallet_id': walletId,
        'color_value': colorValue,
        'icon_code': iconCode,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory SavingsGoal.fromMap(Map<String, Object?> map) {
    final targetDateMs = map['target_date'] as num?;
    return SavingsGoal(
      id: map['id'] as String,
      name: map['name'] as String,
      targetAmount: (map['target_amount'] as num).toDouble(),
      currentAmount: (map['current_amount'] as num).toDouble(),
      targetDate: targetDateMs != null
          ? DateTime.fromMillisecondsSinceEpoch(targetDateMs.toInt())
          : null,
      walletId: map['wallet_id'] as String,
      colorValue: (map['color_value'] as num).toInt(),
      iconCode: (map['icon_code'] as num).toInt(),
      note: map['note'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
