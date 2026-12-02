import 'package:flutter/material.dart';

import '../theme/zentra_theme.dart';

class ZentraTabOption<T> {
  const ZentraTabOption({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

/// Minimal track-and-thumb segmented switcher replacing bulky M3 pills.
class ZentraSegmentedTabs<T> extends StatelessWidget {
  const ZentraSegmentedTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.scrollable = false,
  });

  final List<ZentraTabOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor =
        isDark ? ZentraColors.darkSubtle : ZentraColors.lightSubtle;
    final thumbColor =
        isDark ? ZentraColors.darkCard : ZentraColors.lightCard;
    final borderColor =
        isDark ? ZentraColors.darkBorder : ZentraColors.lightBorder;
    final activeText = isDark ? ZentraColors.alabaster : ZentraColors.ink;
    final mutedText = Theme.of(context).colorScheme.onSurfaceVariant;

    final children = options.map((opt) {
      final isSelected = opt.value == selected;
      final item = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(opt.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: EdgeInsets.symmetric(
            horizontal: scrollable ? 14 : 8,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: isSelected ? thumbColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? Border.all(color: borderColor) : null,
          ),
          child: Text(
            opt.label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? activeText : mutedText,
              letterSpacing: -0.1,
            ),
          ),
        ),
      );
      return scrollable ? item : Expanded(child: item);
    }).toList();

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(11),
      ),
      child: scrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            )
          : Row(children: children),
    );
  }
}
