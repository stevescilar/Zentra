enum CategoryKind {
  expense('Expense'),
  income('Income');

  const CategoryKind(this.label);
  final String label;

  static CategoryKind fromStorage(String value) {
    return CategoryKind.values.firstWhere(
      (e) => e.name == value,
      orElse: () => CategoryKind.expense,
    );
  }
}

class FinanceCategory {
  const FinanceCategory({
    required this.id,
    required this.name,
    required this.kind,
    required this.iconCode,
    required this.colorValue,
    this.keywords = const [],
    this.isDefault = false,
  });

  final String id;
  final String name;
  final CategoryKind kind;
  final int iconCode;
  final int colorValue;
  final List<String> keywords;
  final bool isDefault;

  FinanceCategory copyWith({
    String? id,
    String? name,
    CategoryKind? kind,
    int? iconCode,
    int? colorValue,
    List<String>? keywords,
    bool? isDefault,
  }) {
    return FinanceCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
      keywords: keywords ?? this.keywords,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'icon_code': iconCode,
        'color_value': colorValue,
        'keywords': keywords.join('|'),
        'is_default': isDefault ? 1 : 0,
      };

  factory FinanceCategory.fromMap(Map<String, Object?> map) {
    final rawKeywords = (map['keywords'] as String?) ?? '';
    return FinanceCategory(
      id: map['id'] as String,
      name: map['name'] as String,
      kind: CategoryKind.fromStorage(map['kind'] as String),
      iconCode: (map['icon_code'] as num).toInt(),
      colorValue: (map['color_value'] as num).toInt(),
      keywords: rawKeywords
          .split('|')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      isDefault: ((map['is_default'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
