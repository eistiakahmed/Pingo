import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';
import '../../domain/reminder_item.dart';
import 'read_only_task_card.dart';

/// Interactive monthly calendar + selected-day timeline task list
/// matching the right-hand screen in the design reference.
class ScheduleCalendarView extends StatefulWidget {
  final List<ReminderItem> reminders;
  final VoidCallback onAddTaskTap;

  const ScheduleCalendarView({
    super.key,
    required this.reminders,
    required this.onAddTaskTap,
  });

  @override
  State<ScheduleCalendarView> createState() => _ScheduleCalendarViewState();
}

class _ScheduleCalendarViewState extends State<ScheduleCalendarView> {
  late DateTime _selectedDate;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  IconData _iconForCategory(ReminderCategory category) {
    return switch (category) {
      ReminderCategory.medicine => Icons.medication_outlined,
      ReminderCategory.bill => Icons.receipt_long_outlined,
      ReminderCategory.work => Icons.work_outline_rounded,
      ReminderCategory.personal => Icons.person_outline_rounded,
      ReminderCategory.birthday => Icons.cake_outlined,
      ReminderCategory.document => Icons.description_outlined,
      ReminderCategory.general => Icons.notifications_none_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final headerDate = DateFormat('d MMM, yy').format(_selectedDate);
    final headerWeekday = DateFormat('EEEE').format(_selectedDate);

    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    // Sun = 0 .. Sat = 6
    final firstWeekdayOffset = _displayedMonth.weekday % 7;

    final dayTasks = widget.reminders
        .where((r) => _isSameDay(r.dueAt, _selectedDate))
        .toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final isTodaySelected = _isSameDay(_selectedDate, DateTime.now());
    final listHeading = isTodaySelected
        ? "Today's Tasks"
        : DateFormat('d MMM Tasks').format(_selectedDate);

    return ListView(
      key: const ValueKey('schedule_calendar_view'),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 104),
      children: [
        // Month & Selected Date Header
        Row(
          children: [
            Text(
              headerDate,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              headerWeekday,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: p.textMuted,
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => _shiftMonth(-1),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.chevron_left_rounded,
                color: p.textSecondary,
                size: 22,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => _shiftMonth(1),
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.chevron_right_rounded,
                color: p.textSecondary,
                size: 22,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Weekday Labels
        Row(
          children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF8B91A0),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),

        // Calendar Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: firstWeekdayOffset + daysInMonth,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 1.32,
          ),
          itemBuilder: (context, index) {
            if (index < firstWeekdayOffset) {
              return const SizedBox.shrink();
            }
            final dayNum = index - firstWeekdayOffset + 1;
            final cellDate = DateTime(
              _displayedMonth.year,
              _displayedMonth.month,
              dayNum,
            );
            final isSelected = _isSameDay(cellDate, _selectedDate);
            final cellTasks = widget.reminders
                .where((r) => _isSameDay(r.dueAt, cellDate))
                .toList();

            return GestureDetector(
              onTap: () => setState(() => _selectedDate = cellDate),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? p.primaryFill : Colors.transparent,
                    ),
                    child: Text(
                      '$dayNum',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isSelected ? p.onPrimaryFill : p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (cellTasks.isNotEmpty)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: cellTasks.take(3).map((t) {
                        final dotColor = categoryBadgeColor(
                          t.category,
                          isDark: p.isDark,
                        );
                        return Container(
                          width: 4,
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dotColor,
                          ),
                        );
                      }).toList(),
                    )
                  else
                    const SizedBox(height: 4),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: 18),

        // Selected Day Tasks Header + Quick Add Button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              listHeading,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            InkWell(
              onTap: widget.onAddTaskTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.brandViolet,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (dayTasks.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.event_available_outlined,
                  color: p.textMuted,
                  size: 24,
                ),
                const SizedBox(height: 8),
                Text(
                  'No tasks scheduled for this day',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              for (var i = 0; i < dayTasks.length; i++) ...[
                if (i > 0) const Divider(height: 22),
                _TimelineTaskRow(
                  item: dayTasks[i],
                  icon: _iconForCategory(dayTasks[i].category),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _TimelineTaskRow extends StatelessWidget {
  final ReminderItem item;
  final IconData icon;

  const _TimelineTaskRow({
    required this.item,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final catColor = categoryBadgeColor(item.category, isDark: p.isDark);
    final timeStr = DateFormat.jm().format(item.dueAt);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Icon(icon, size: 20, color: catColor),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.category.displayLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: p.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: item.isDone ? p.textMuted : p.textPrimary,
                  decoration: item.isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.isDone ? '$timeStr · Completed' : timeStr,
                style: TextStyle(
                  fontSize: 12.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: item.isDone ? p.success : p.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
