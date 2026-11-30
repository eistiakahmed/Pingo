import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';
import '../state/home_reminder_provider.dart';
import '../widgets/read_only_task_card.dart';

/// Read-only autonomous task ledger screen using grouped tonal surfaces.
class MyRemindersScreen extends ConsumerWidget {
  const MyRemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppColors.of(context);
    final reminderState = ref.watch(homeReminderProvider);

    final scheduled = reminderState.scheduledReminders
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final completed = reminderState.completedReminders
      ..sort((a, b) => b.dueAt.compareTo(a.dueAt));

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        title: Text(
          'All tasks',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: p.textPrimary,
          ),
        ),
      ),
      body: scheduled.isEmpty && completed.isEmpty
          ? _buildEmptyState(p)
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                if (scheduled.isNotEmpty) ...[
                  _sectionHeader(p, 'Scheduled · ${scheduled.length}'),
                  TaskListSurface(items: scheduled),
                  const SizedBox(height: 20),
                ],
                if (completed.isNotEmpty) ...[
                  _sectionHeader(p, 'Completed · ${completed.length}'),
                  TaskListSurface(items: completed.take(20).toList()),
                ],
              ],
            ),
    );
  }

  Widget _sectionHeader(PenguinPalette p, String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: p.textSecondary,
        ),
      ),
    );
  }

  Widget _buildEmptyState(PenguinPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.schedule_rounded,
              color: p.textMuted,
              size: 28,
            ),
            const SizedBox(height: 12),
            Text(
              'No tasks yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Send a voice note or message in chat to schedule an alarm automatically.',
              style: TextStyle(
                fontSize: 13,
                color: p.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
