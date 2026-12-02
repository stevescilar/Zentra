import 'bill_reminder.dart';

class LoanBill {
  const LoanBill({
    required this.id,
    required this.title,
    this.lender = '',
    required this.principalAmount,
    required this.remainingBalance,
    required this.installmentAmount,
    this.interestRate = 0.0,
    required this.nextDueDate,
    this.frequency = BillFrequency.monthly,
    required this.walletId,
    this.categoryId = 'cat_loans',
    this.isSettled = false,
    this.lastPaidDate,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String lender;
  final double principalAmount;
  final double remainingBalance;
  final double installmentAmount;
  final double interestRate;
  final DateTime nextDueDate;
  final BillFrequency frequency;
  final String walletId;
  final String categoryId;
  final bool isSettled;
  final DateTime? lastPaidDate;
  final String? note;
  final DateTime createdAt;

  double get paidAmount =>
      (principalAmount - remainingBalance).clamp(0.0, principalAmount);

  double get progress =>
      principalAmount <= 0 ? 0.0 : (paidAmount / principalAmount).clamp(0.0, 1.0);

  int get daysUntilDue {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(nextDueDate.year, nextDueDate.month, nextDueDate.day);
    return target.difference(today).inDays;
  }

  bool get isOverdue => !isSettled && daysUntilDue < 0;
  bool get isDueSoon => !isSettled && daysUntilDue >= 0 && daysUntilDue <= 5;

  LoanBill copyWith({
    String? id,
    String? title,
    String? lender,
    double? principalAmount,
    double? remainingBalance,
    double? installmentAmount,
    double? interestRate,
    DateTime? nextDueDate,
    BillFrequency? frequency,
    String? walletId,
    String? categoryId,
    bool? isSettled,
    DateTime? lastPaidDate,
    String? note,
    DateTime? createdAt,
  }) {
    return LoanBill(
      id: id ?? this.id,
      title: title ?? this.title,
      lender: lender ?? this.lender,
      principalAmount: principalAmount ?? this.principalAmount,
      remainingBalance: remainingBalance ?? this.remainingBalance,
      installmentAmount: installmentAmount ?? this.installmentAmount,
      interestRate: interestRate ?? this.interestRate,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      frequency: frequency ?? this.frequency,
      walletId: walletId ?? this.walletId,
      categoryId: categoryId ?? this.categoryId,
      isSettled: isSettled ?? this.isSettled,
      lastPaidDate: lastPaidDate ?? this.lastPaidDate,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'lender': lender,
        'principal_amount': principalAmount,
        'remaining_balance': remainingBalance,
        'installment_amount': installmentAmount,
        'interest_rate': interestRate,
        'next_due_date': nextDueDate.millisecondsSinceEpoch,
        'frequency': frequency.name,
        'wallet_id': walletId,
        'category_id': categoryId,
        'is_settled': isSettled ? 1 : 0,
        'last_paid_date': lastPaidDate?.millisecondsSinceEpoch,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory LoanBill.fromMap(Map<String, Object?> map) {
    final lastPaid = map['last_paid_date'] as num?;
    return LoanBill(
      id: map['id'] as String,
      title: map['title'] as String,
      lender: (map['lender'] as String?) ?? '',
      principalAmount: (map['principal_amount'] as num).toDouble(),
      remainingBalance: (map['remaining_balance'] as num).toDouble(),
      installmentAmount: (map['installment_amount'] as num).toDouble(),
      interestRate: (map['interest_rate'] as num?)?.toDouble() ?? 0.0,
      nextDueDate: DateTime.fromMillisecondsSinceEpoch(
        (map['next_due_date'] as num).toInt(),
      ),
      frequency: BillFrequency.fromStorage(
        (map['frequency'] as String?) ?? 'monthly',
      ),
      walletId: map['wallet_id'] as String,
      categoryId: (map['category_id'] as String?) ?? 'cat_loans',
      isSettled: ((map['is_settled'] as num?)?.toInt() ?? 0) == 1,
      lastPaidDate: lastPaid != null
          ? DateTime.fromMillisecondsSinceEpoch(lastPaid.toInt())
          : null,
      note: map['note'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
