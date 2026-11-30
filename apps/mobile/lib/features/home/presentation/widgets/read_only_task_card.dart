import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';
import '../../domain/reminder_item.dart';

/// Shared category accent color helper for autonomous LLM-assigned categories.
Color categoryBadgeColor(ReminderCategory category, {bool isDark = true}) {
  switch (category) {
    case ReminderCategory.medicine:
      return isDark ? const Color(0xFFE5484D) : const Color(0xFFC93035);
    case ReminderCategory.bill:
      return isDark ? PenguinPalette.dark.accent : PenguinPalette.light.accent;
    case ReminderCategory.work:
      return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    case ReminderCategory.personal:
      return isDark
          ? PenguinPalette.dark.textPrimary
          : PenguinPalette.light.textPrimary;
    case ReminderCategory.birthday:
      return isDark ? PenguinPalette.dark.success : PenguinPalette.light.success;
    case ReminderCategory.document:
      return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
    case ReminderCategory.general:
      return isDark
          ? PenguinPalette.dark.textSecondary
          : PenguinPalette.light.textSecondary;
  }
}

/// Groups read-only tasks inside one clean, borderless tonal surface
/// separated by inset hairline dividers instead of stacked bordered boxes.
class TaskListSurface extends StatelessWidget {
  final List<ReminderItem> items;

  const TaskListSurface({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 36, endIndent: 16),
            ReadOnlyTaskCard(item: items[i]),
          ],
        ],
      ),
    );
  }
}

/// Clean, de-boxed read-only task row displaying sentence-case category metadata
/// and automated `Scheduled` / `Completed` lifecycle status.
class ReadOnlyTaskCard extends StatelessWidget {
  final ReminderItem item;

  const ReadOnlyTaskCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final catColor = categoryBadgeColor(item.category, isDark: p.isDark);
    final timeStr = DateFormat.jm().format(item.dueAt);
    final dateStr = DateFormat('d MMM').format(item.dueAt);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.isDone ? p.success : catColor,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: item.isDone ? p.textMuted : p.textPrimary,
                    decoration:
                        item.isDone ? TextDecoration.lineThrough : null,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.category.displayLabel} · $timeStr, $dateStr',
                  style: TextStyle(
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: p.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            item.isDone ? 'Done' : 'Scheduled',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: item.isDone ? p.success : p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
