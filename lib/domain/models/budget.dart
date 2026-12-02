class Budget {
  const Budget({
    required this.id,
    this.categoryId,
    required this.name,
    required this.limitAmount,
    required this.year,
    required this.month,
    this.alertThreshold = 0.8,
  });

  final String id;
  final String? categoryId; // null => overall monthly spending cap
  final String name;
  final double limitAmount;
  final int year;
  final int month;
  final double alertThreshold;

  Budget copyWith({
    String? id,
    String? categoryId,
    String? name,
    double? limitAmount,
    int? year,
    int? month,
    double? alertThreshold,
  }) {
    return Budget(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      limitAmount: limitAmount ?? this.limitAmount,
      year: year ?? this.year,
      month: month ?? this.month,
      alertThreshold: alertThreshold ?? this.alertThreshold,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'category_id': categoryId,
        'name': name,
        'limit_amount': limitAmount,
        'year': year,
        'month': month,
        'alert_threshold': alertThreshold,
      };

  factory Budget.fromMap(Map<String, Object?> map) {
    return Budget(
      id: map['id'] as String,
      categoryId: map['category_id'] as String?,
      name: map['name'] as String,
      limitAmount: (map['limit_amount'] as num).toDouble(),
      year: (map['year'] as num).toInt(),
      month: (map['month'] as num).toInt(),
      alertThreshold: (map['alert_threshold'] as num?)?.toDouble() ?? 0.8,
    );
  }
}
