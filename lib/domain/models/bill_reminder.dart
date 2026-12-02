enum BillFrequency {
  once('One-time'),
  weekly('Weekly'),
  monthly('Monthly'),
  quarterly('Quarterly'),
  yearly('Yearly');

  const BillFrequency(this.label);
  final String label;

  static BillFrequency fromStorage(String value) {
    return BillFrequency.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BillFrequency.monthly,
    );
  }

  DateTime nextDueDate(DateTime from) {
    return switch (this) {
      BillFrequency.once => from,
      BillFrequency.weekly => from.add(const Duration(days: 7)),
      BillFrequency.monthly => DateTime(from.year, from.month + 1, from.day),
      BillFrequency.quarterly => DateTime(from.year, from.month + 3, from.day),
      BillFrequency.yearly => DateTime(from.year + 1, from.month, from.day),
    };
  }
}

class BillReminder {
  const BillReminder({
    required this.id,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.walletId,
    required this.dueDate,
    this.frequency = BillFrequency.monthly,
    this.isPaid = false,
    this.lastPaidDate,
    this.reminderDaysBefore = 3,
    this.paybillOrAccount,
    this.note,
  });

  final String id;
  final String title;
  final double amount;
  final String categoryId;
  final String walletId;
  final DateTime dueDate;
  final BillFrequency frequency;
  final bool isPaid;
  final DateTime? lastPaidDate;
  final int reminderDaysBefore;
  final String? paybillOrAccount;
  final String? note;

  int get daysUntilDue {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return target.difference(today).inDays;
  }

  bool get isOverdue => !isPaid && daysUntilDue < 0;
  bool get isDueSoon => !isPaid && daysUntilDue >= 0 && daysUntilDue <= reminderDaysBefore;

  BillReminder copyWith({
    String? id,
    String? title,
    double? amount,
    String? categoryId,
    String? walletId,
    DateTime? dueDate,
    BillFrequency? frequency,
    bool? isPaid,
    DateTime? lastPaidDate,
    int? reminderDaysBefore,
    String? paybillOrAccount,
    String? note,
  }) {
    return BillReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      dueDate: dueDate ?? this.dueDate,
      frequency: frequency ?? this.frequency,
      isPaid: isPaid ?? this.isPaid,
      lastPaidDate: lastPaidDate ?? this.lastPaidDate,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      paybillOrAccount: paybillOrAccount ?? this.paybillOrAccount,
      note: note ?? this.note,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'category_id': categoryId,
        'wallet_id': walletId,
        'due_date': dueDate.millisecondsSinceEpoch,
        'frequency': frequency.name,
        'is_paid': isPaid ? 1 : 0,
        'last_paid_date': lastPaidDate?.millisecondsSinceEpoch,
        'reminder_days_before': reminderDaysBefore,
        'paybill_or_account': paybillOrAccount,
        'note': note,
      };

  factory BillReminder.fromMap(Map<String, Object?> map) {
    final lastPaid = map['last_paid_date'] as num?;
    return BillReminder(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      categoryId: map['category_id'] as String,
      walletId: map['wallet_id'] as String,
      dueDate: DateTime.fromMillisecondsSinceEpoch(
        (map['due_date'] as num).toInt(),
      ),
      frequency: BillFrequency.fromStorage(
        (map['frequency'] as String?) ?? 'monthly',
      ),
      isPaid: ((map['is_paid'] as num?)?.toInt() ?? 0) == 1,
      lastPaidDate: lastPaid != null
          ? DateTime.fromMillisecondsSinceEpoch(lastPaid.toInt())
          : null,
      reminderDaysBefore:
          (map['reminder_days_before'] as num?)?.toInt() ?? 3,
      paybillOrAccount: map['paybill_or_account'] as String?,
      note: map['note'] as String?,
    );
  }
}
