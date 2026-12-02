import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ZentraFormatters {
  ZentraFormatters._();

  static final NumberFormat _wholeFormat = NumberFormat('#,##0');
  static final NumberFormat _decimalFormat = NumberFormat('#,##0.00');
  static final DateFormat _shortDate = DateFormat('MMM d, yyyy');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  static String money(
    double amount, {
    String currency = 'KES',
    bool showDecimals = false,
    bool signed = false,
  }) {
    final absVal = amount.abs();
    final hasCents = (absVal - absVal.truncateToDouble()).abs() > 0.005;
    final formatted = (showDecimals || hasCents)
        ? _decimalFormat.format(absVal)
        : _wholeFormat.format(absVal);
    final sign = amount < 0 ? '-' : (signed && amount > 0 ? '+' : '');
    return '$sign$currency $formatted';
  }

  static String compactMoney(double amount, {String currency = 'KES'}) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 1000000) {
      return '$sign$currency ${(abs / 1000000).toStringAsFixed(1)}M';
    }
    if (abs >= 10000) {
      return '$sign$currency ${(abs / 1000).toStringAsFixed(0)}K';
    }
    if (abs >= 1000) {
      return '$sign$currency ${(abs / 1000).toStringAsFixed(1)}K';
    }
    return money(amount, currency: currency);
  }

  static String relativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return 'Today • ${_timeFormat.format(date)}';
    if (diff == 1) return 'Yesterday • ${_timeFormat.format(date)}';
    if (diff > 1 && diff < 7) return DateFormat('EEEE').format(date);
    return _shortDate.format(date);
  }

  static String shortDate(DateTime date) => _shortDate.format(date);

  static String dueLabel(int daysUntilDue, bool isPaid) {
    if (isPaid) return 'Paid';
    if (daysUntilDue < 0) return 'Overdue by ${daysUntilDue.abs()}d';
    if (daysUntilDue == 0) return 'Due today';
    if (daysUntilDue == 1) return 'Due tomorrow';
    return 'Due in ${daysUntilDue}d';
  }
}

/// Maps persisted icon code points to compile-time `const IconData` values
/// so release builds with `--tree-shake-icons` always retain every icon.
class ZentraIcons {
  ZentraIcons._();

  static const List<IconData> palette = [
    Icons.shopping_basket_rounded,
    Icons.restaurant_rounded,
    Icons.directions_car_rounded,
    Icons.bolt_rounded,
    Icons.home_rounded,
    Icons.wifi_rounded,
    Icons.local_hospital_rounded,
    Icons.shopping_bag_rounded,
    Icons.movie_rounded,
    Icons.swap_horiz_rounded,
    Icons.work_rounded,
    Icons.trending_up_rounded,
    Icons.phone_android_rounded,
    Icons.account_balance_rounded,
    Icons.payments_rounded,
    Icons.credit_card_rounded,
    Icons.shield_rounded,
    Icons.flight_takeoff_rounded,
    Icons.savings_rounded,
    Icons.school_rounded,
    Icons.pets_rounded,
    Icons.request_quote_rounded,
  ];

  static final Map<int, IconData> _byCode = {
    for (final icon in palette) icon.codePoint: icon,
  };

  static IconData fromCode(int codePoint) {
    return _byCode[codePoint] ?? Icons.category_rounded;
  }
}
