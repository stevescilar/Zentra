enum WalletType {
  mobileMoney('Mobile Money'),
  bank('Bank Account'),
  cash('Cash'),
  card('Card'),
  savings('Savings');

  const WalletType(this.label);
  final String label;

  static WalletType fromStorage(String value) {
    return WalletType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => WalletType.cash,
    );
  }
}

class AccountWallet {
  const AccountWallet({
    required this.id,
    required this.name,
    required this.type,
    required this.balance,
    this.currency = 'KES',
    required this.colorValue,
    required this.iconCode,
    this.accountNumberHint,
    this.isDefault = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final WalletType type;
  final double balance;
  final String currency;
  final int colorValue;
  final int iconCode;
  final String? accountNumberHint;
  final bool isDefault;
  final DateTime createdAt;

  AccountWallet copyWith({
    String? id,
    String? name,
    WalletType? type,
    double? balance,
    String? currency,
    int? colorValue,
    int? iconCode,
    String? accountNumberHint,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return AccountWallet(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      colorValue: colorValue ?? this.colorValue,
      iconCode: iconCode ?? this.iconCode,
      accountNumberHint: accountNumberHint ?? this.accountNumberHint,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'balance': balance,
        'currency': currency,
        'color_value': colorValue,
        'icon_code': iconCode,
        'account_number_hint': accountNumberHint,
        'is_default': isDefault ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory AccountWallet.fromMap(Map<String, Object?> map) {
    return AccountWallet(
      id: map['id'] as String,
      name: map['name'] as String,
      type: WalletType.fromStorage(map['type'] as String),
      balance: (map['balance'] as num).toDouble(),
      currency: (map['currency'] as String?) ?? 'KES',
      colorValue: (map['color_value'] as num).toInt(),
      iconCode: (map['icon_code'] as num).toInt(),
      accountNumberHint: map['account_number_hint'] as String?,
      isDefault: ((map['is_default'] as num?)?.toInt() ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
