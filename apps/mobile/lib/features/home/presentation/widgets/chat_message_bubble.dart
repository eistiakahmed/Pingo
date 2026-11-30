import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/voice_audio_player_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../voice_capture/data/voice_command_api_service.dart';
import '../../domain/chat_message.dart';
import '../../domain/reminder_item.dart';
import 'read_only_task_card.dart';

/// Editorial Penguin assistant message & unified tool cards.
/// - User prompts sit inside a quiet, borderless tonal pill (`p.surface`).
/// - Assistant replies read cleanly on the canvas as open prose, with compact
///   tonal cards (`p.card`) reserved for voice notes, reminders, and documents.
class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;

  const ChatMessageBubble({
    super.key,
    required this.message,
  });

  String get _timeStr => DateFormat('HH:mm').format(message.timestamp);

  String get _dueStr {
    final d = message.reminderDueAt!;
    return '${DateFormat.jm().format(d)} · ${DateFormat('d MMM').format(d)}';
  }

  String _formatAudioDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString();
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (message.isAlarmTriggeredAlert) {
      return _buildTriggeredAlarmCard(context);
    }
    if (message.isUser) return _buildUserBubble(context);
    return _buildAssistantTurn(context);
  }

  // ─────────────── TRIGGERED COMPLETION CARD ───────────────

  Widget _buildTriggeredAlarmCard(BuildContext context) {
    final p = AppColors.of(context);
    final cat = ReminderCategory.fromBackendString(message.reminderCategory);
    final catColor = categoryBadgeColor(cat, isDark: p.isDark);
    final maxWidth = MediaQuery.sizeOf(context).width * 0.88;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 18),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: p.success.withValues(alpha: p.isDark ? 0.16 : 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_rounded, color: p.success, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${cat.displayLabel} · Completed',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: catColor,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _timeStr,
                        style: TextStyle(
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message.reminderTitle ?? message.text,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────── QUIET TONAL USER BUBBLE (RIGHT) ───────────────────

  Widget _buildUserBubble(BuildContext context) {
    final p = AppColors.of(context);
    final maxWidth = MediaQuery.sizeOf(context).width * 0.78;

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 18),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.hasBundledAttachments) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.bundledAttachments.map((name) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.attach_file_rounded,
                          size: 13,
                          color: p.accent,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: p.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message.text,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  color: p.textPrimary,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────── EDITORIAL ASSISTANT TURN (OPEN PROSE + TOOL CARDS) ─────────────────

  Widget _buildAssistantTurn(BuildContext context) {
    final isEmptyBody = message.text.isEmpty &&
        !message.hasAudio &&
        !message.hasReminder &&
        !message.hasDocument;
    if (isEmptyBody) return const SizedBox.shrink();

    final p = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.text.isNotEmpty)
            Text(
              message.text,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: p.textPrimary,
                height: 1.5,
              ),
            ),
          if (message.hasReminder) ...[
            if (message.text.isNotEmpty) const SizedBox(height: 10),
            _buildReadOnlyScheduledCard(p),
          ],
          if (message.hasDocument) ...[
            if (message.text.isNotEmpty || message.hasReminder)
              const SizedBox(height: 10),
            _buildDocumentSlip(context, p),
          ],
          if (message.hasAudio) ...[
            if (message.text.isNotEmpty ||
                message.hasReminder ||
                message.hasDocument)
              const SizedBox(height: 10),
            _buildVoiceNoteBar(p),
          ],
        ],
      ),
    );
  }

  Widget _buildVoiceNoteBar(PenguinPalette p) {
    final playerService = VoiceAudioPlayerService.instance;
    return ListenableBuilder(
      listenable: playerService,
      builder: (context, _) {
        final isActive = playerService.isActiveMessage(message.id);
        final isPlaying = isActive && playerService.isPlaying;
        final isLoading = isActive && playerService.isLoading;
        final pos = isActive ? playerService.position : Duration.zero;
        final dur = isActive ? playerService.duration : Duration.zero;

        final maxMs =
            dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
        final curMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () {
                  playerService.toggleOrPlay(
                    messageId: message.id,
                    audioUrl: message.audioUrl!,
                  );
                },
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.accent,
                  ),
                  child: isLoading
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onAccent,
                          ),
                        )
                      : Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: p.onAccent,
                          size: 20,
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 5,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 10,
                    ),
                    activeTrackColor: p.accent,
                    inactiveTrackColor: p.surface,
                    thumbColor: p.primaryFill,
                  ),
                  child: Slider(
                    value: curMs,
                    min: 0.0,
                    max: maxMs,
                    onChanged: isActive && dur.inMilliseconds > 0
                        ? (val) {
                            playerService.seekForMessage(
                              message.id,
                              Duration(milliseconds: val.round()),
                            );
                          }
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isActive
                    ? _formatAudioDuration(pos)
                    : (dur > Duration.zero ? _formatAudioDuration(dur) : '0:00'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: p.textMuted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReadOnlyScheduledCard(PenguinPalette p) {
    final cat = ReminderCategory.fromBackendString(message.reminderCategory);
    final catColor = categoryBadgeColor(cat, isDark: p.isDark);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: catColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                cat.displayLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: catColor,
                ),
              ),
              const Spacer(),
              Text(
                _dueStr,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: p.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            message.reminderTitle!,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentSlip(BuildContext context, PenguinPalette p) {
    final cat = ReminderCategory.fromBackendString(
      message.documentCategory ?? 'DOCUMENT',
    );
    final catColor = categoryBadgeColor(cat, isDark: p.isDark);
    final downloadable =
        message.documentAttachments.where((a) => a.hasDownloadUrl).toList();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.description_outlined,
                color: p.accent,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message.documentTitle ?? 'Saved Document',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                cat.displayLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: catColor,
                ),
              ),
            ],
          ),
          if (message.documentContent != null &&
              message.documentContent!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              message.documentContent!.trim(),
              style: TextStyle(
                fontSize: 12.5,
                color: p.textSecondary,
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (downloadable.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: downloadable.map((att) {
                return InkWell(
                  key: ValueKey('doc_download_${att.stagingId}_${att.filename}'),
                  onTap: () => _handleDownloadAttachment(context, att),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.download_rounded,
                          size: 16,
                          color: p.accent,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            att.filename,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleDownloadAttachment(
    BuildContext context,
    DocumentAttachmentRef att,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final savedPath = await VoiceCommandApiService.instance.downloadAttachment(
        urlOrPath: att.downloadUrl,
        filename: att.filename,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Downloaded ${att.filename} to $savedPath'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Could not download ${att.filename}: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
