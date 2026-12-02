import 'category.dart';
import 'transaction_item.dart';

enum AnalyticsGranularity {
  daily('Daily'),
  monthly('Monthly'),
  yearly('Yearly');

  const AnalyticsGranularity(this.label);
  final String label;
}

class PeriodBucket {
  const PeriodBucket({
    required this.label,
    required this.fullLabel,
    required this.start,
    required this.end,
    required this.expense,
    required this.income,
  });

  final String label;
  final String fullLabel;
  final DateTime start;
  final DateTime end;
  final double expense;
  final double income;

  double get net => income - expense;
}

class CategorySpend {
  const CategorySpend({
    required this.category,
    required this.amount,
    required this.percentage,
    required this.transactionCount,
  });

  final FinanceCategory category;
  final double amount;
  final double percentage;
  final int transactionCount;
}

class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.granularity,
    required this.rangeLabel,
    required this.rangeStart,
    required this.rangeEnd,
    required this.totalExpense,
    required this.totalIncome,
    required this.averageExpensePerBucket,
    required this.buckets,
    required this.categoryBreakdown,
    required this.transactions,
  });

  final AnalyticsGranularity granularity;
  final String rangeLabel;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final double totalExpense;
  final double totalIncome;
  final double averageExpensePerBucket;
  final List<PeriodBucket> buckets;
  final List<CategorySpend> categoryBreakdown;
  final List<TransactionItem> transactions;

  double get netSavings => totalIncome - totalExpense;
  double get savingsRate =>
      totalIncome <= 0 ? 0.0 : ((totalIncome - totalExpense) / totalIncome);
  CategorySpend? get topCategory =>
      categoryBreakdown.isEmpty ? null : categoryBreakdown.first;
}
