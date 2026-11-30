import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/network/providers.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/voice_audio_player_service.dart';
import '../../../action_stream/domain/ai_models.dart';
import '../../../voice_capture/data/voice_command_api_service.dart';
import '../../domain/chat_message.dart';
import '../../domain/reminder_item.dart';
import 'chat_archive_service.dart';
import 'home_reminder_provider.dart';

class PingoChatState {
  final List<ChatMessage> messages;
  final List<StagedAttachmentPreviewItem> stagedAttachments;
  final bool isStagingAttachment;
  final bool isThinking;
  final String language;
  final String sessionId;

  const PingoChatState({
    this.messages = const [],
    this.stagedAttachments = const [],
    this.isStagingAttachment = false,
    this.isThinking = false,
    this.language = 'en',
    required this.sessionId,
  });

  PingoChatState copyWith({
    List<ChatMessage>? messages,
    List<StagedAttachmentPreviewItem>? stagedAttachments,
    bool? isStagingAttachment,
    bool? isThinking,
    String? language,
    String? sessionId,
  }) {
    return PingoChatState(
      messages: messages ?? this.messages,
      stagedAttachments: stagedAttachments ?? this.stagedAttachments,
      isStagingAttachment: isStagingAttachment ?? this.isStagingAttachment,
      isThinking: isThinking ?? this.isThinking,
      language: language ?? this.language,
      sessionId: sessionId ?? this.sessionId,
    );
  }
}

class PingoChatNotifier extends StateNotifier<PingoChatState> {
  final Ref _ref;
  StreamSubscription<TriggeredAlarmEvent>? _alarmSub;
  final Set<int> _shownTriggerIds = {};

  PingoChatNotifier(this._ref)
      : super(PingoChatState(sessionId: const Uuid().v4())) {
    ChatArchiveService.instance.clearActiveMessages();
    _listenForTriggeredAlarms();
  }

  void _listenForTriggeredAlarms() {
    _alarmSub = NotificationService.instance.onAlarmTriggered.listen((event) {
      if (_shownTriggerIds.contains(event.id)) return;
      _shownTriggerIds.add(event.id);

      // Ensure zero-touch auto-completion runs immediately
      _ref
          .read(homeReminderProvider.notifier)
          .autoCompleteDueTasks(triggeredSafeId: event.id);

      final timeStr = DateFormat.jm().format(event.scheduledDate);
      final alertBubble = ChatMessage(
        id: const Uuid().v4(),
        text: 'Reminder completed ($timeStr): ${event.title}',
        isUser: false,
        timestamp: DateTime.now(),
        isAlarmTriggeredAlert: true,
        reminderTitle: event.title,
        reminderDueAt: event.scheduledDate,
      );
      _appendBotMessage(alertBubble);
    });
  }

  void reconcileTriggeredRemindersOnResume() {
    _ref.read(homeReminderProvider.notifier).autoCompleteDueTasks();
    final now = DateTime.now();
    final completedRecent = _ref
        .read(homeReminderProvider)
        .completedReminders
        .where((r) => now.difference(r.dueAt).inHours <= 2 && !r.dueAt.isAfter(now))
        .toList();

    for (final item in completedRecent) {
      final safeId = item.id.hashCode.abs() % 2147483647;
      if (_shownTriggerIds.contains(safeId)) continue;
      _shownTriggerIds.add(safeId);
      final timeStr = DateFormat.jm().format(item.dueAt);
      _appendBotMessage(
        ChatMessage(
          id: const Uuid().v4(),
          text: 'Reminder completed ($timeStr): ${item.title}',
          isUser: false,
          timestamp: DateTime.now(),
          isAlarmTriggeredAlert: true,
          reminderId: item.id,
          reminderTitle: item.title,
          reminderDueAt: item.dueAt,
          reminderCategory: item.category.badgeLabel,
        ),
      );
    }
  }

  @override
  void dispose() {
    _alarmSub?.cancel();
    super.dispose();
  }

  void setLanguage(String lang) {
    if (state.language == lang) return;
    state = state.copyWith(language: lang);
  }

  void suspendServices() {
    VoiceAudioPlayerService.instance.stop();
  }

  void startNewChat() {
    state = state.copyWith(
      messages: [],
      sessionId: const Uuid().v4(),
      isThinking: false,
    );
    ChatArchiveService.instance.clearActiveMessages();
  }

  // ───── Directive 3: Decoupled Attachment Staging (Composer Preview) ─────

  /// Uploads an image or document to `POST /api/attachments/stage` and places it in
  /// the uncommitted composer preview strip WITHOUT auto-sending.
  Future<bool> stageAttachmentForComposer(String filePath) async {
    state = state.copyWith(isStagingAttachment: true);
    try {
      final staged = await VoiceCommandApiService.instance.stageAttachment(
        filePath: filePath,
      );
      state = state.copyWith(
        stagedAttachments: [...state.stagedAttachments, staged],
        isStagingAttachment: false,
      );
      return true;
    } catch (e) {
      debugPrint('[PingoChat] Attachment staging error: $e');
      state = state.copyWith(isStagingAttachment: false);
      return false;
    }
  }

  void removeStagedPreview(String stagingId) {
    state = state.copyWith(
      stagedAttachments: state.stagedAttachments
          .where((s) => s.stagingId != stagingId)
          .toList(),
    );
  }

  // ───── Bundled Voice Transmission (`POST /api/voice-command`) ─────

  Future<void> sendVoiceCommandFile(String m4aPath) async {
    final pendingStaged = List<StagedAttachmentPreviewItem>.from(
      state.stagedAttachments,
    );
    final stagingIds = pendingStaged.map((s) => s.stagingId).toList();

    state = state.copyWith(
      isThinking: true,
      stagedAttachments: const [], // Clear composer preview immediately on send
    );

    try {
      final result = await VoiceCommandApiService.instance.uploadVoiceCommand(
        filePath: m4aPath,
        stagingIds: stagingIds.isEmpty ? null : stagingIds,
      );

      _applyAssistantTurnResult(
        result: result,
        fallbackAttachmentNames: pendingStaged.map((e) => e.filename).toList(),
        autoPlayVoice: false,
      );
    } catch (e) {
      debugPrint('[PingoChat] Voice command error: $e');
      // Restore staged preview items so user doesn't lose staged attachments on network hiccup
      final errBubble = ChatMessage(
        id: const Uuid().v4(),
        text: 'Could not process voice note right now. Please check your connection and try again.',
        isUser: false,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        stagedAttachments: pendingStaged,
        messages: [...state.messages, errBubble],
        isThinking: false,
      );
    }
  }

  // ───── Text & Bundled Attachment Transmission ─────

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    final pendingStaged = List<StagedAttachmentPreviewItem>.from(
      state.stagedAttachments,
    );
    if (trimmed.isEmpty && pendingStaged.isEmpty) return;
    if (state.isStagingAttachment) return;

    final effectiveText =
        trimmed.isNotEmpty ? trimmed : 'Save and review attached document';
    final stagingIds = pendingStaged.map((s) => s.stagingId).toList();
    final attachmentNames = pendingStaged.map((e) => e.filename).toList();

    final userBubble = ChatMessage(
      id: const Uuid().v4(),
      text: effectiveText,
      isUser: true,
      timestamp: DateTime.now(),
      bundledAttachments: attachmentNames,
    );

    state = state.copyWith(
      messages: [...state.messages, userBubble],
      isThinking: true,
      stagedAttachments: const [],
    );

    try {
      final result =
          await VoiceCommandApiService.instance.sendBundledTextMessage(
        message: effectiveText,
        stagingIds: stagingIds,
        synthesizeTts: false,
      );
      _applyAssistantTurnResult(
        result: result,
        fallbackAttachmentNames: attachmentNames,
        autoPlayVoice: false,
        appendUserBubble: false,
      );
    } catch (e) {
      debugPrint('[PingoChat] Assistant message error: $e');
      state = state.copyWith(
        stagedAttachments: pendingStaged,
        messages: [
          ...state.messages,
          ChatMessage(
            id: const Uuid().v4(),
            text:
                'Could not reach Pingo right now. Please check your connection and try again.',
            isUser: false,
            timestamp: DateTime.now(),
          ),
        ],
        isThinking: false,
      );
    }
  }

  void _applyAssistantTurnResult({
    required VoiceCommandResult result,
    required List<String> fallbackAttachmentNames,
    required bool autoPlayVoice,
    bool appendUserBubble = true,
  }) {
    final bundledNames = result.bundledAttachments.isNotEmpty
        ? result.bundledAttachments
            .map((m) => (m['filename']?.toString() ?? 'attachment').trim())
            .toList()
        : fallbackAttachmentNames;

    final userBubble = ChatMessage(
      id: const Uuid().v4(),
      text: result.userSaid.isNotEmpty ? result.userSaid : '🎤 Voice note',
      isUser: true,
      timestamp: DateTime.now(),
      bundledAttachments: bundledNames,
    );

    String? scheduledReminderId;
    String? scheduledTitle;
    DateTime? scheduledDueAt;
    String? scheduledCategoryBadge;
    String? savedDocTitle;
    String? savedDocCategory;
    String? savedDocContent;
    final docAttachments = <DocumentAttachmentRef>[];

    for (final action in result.actions) {
      if (action.tool == 'set_reminder') {
        final rawTitle =
            (action.arguments['task_title']?.toString() ?? 'Reminder').trim();
        final rawTime =
            (action.arguments['reminder_time']?.toString() ?? '').trim();
        final parsedDue = DateTime.tryParse(rawTime)?.toLocal() ??
            DateTime.now().add(const Duration(hours: 1));
        final cat = ReminderCategory.fromBackendString(action.category);

        final remId = action.recordId ?? const Uuid().v4();
        final item = ReminderItem(
          id: remId,
          title: rawTitle.isNotEmpty ? rawTitle : 'Reminder',
          dueAt: parsedDue,
          category: cat,
          priority: ReminderPriority.important,
        );

        _ref.read(homeReminderProvider.notifier).addReminder(item);

        scheduledReminderId = remId;
        scheduledTitle = item.title;
        scheduledDueAt = parsedDue;
        scheduledCategoryBadge = cat.badgeLabel;
      } else if (action.tool == 'save_documentation' ||
          action.tool == 'get_documentation') {
        savedDocTitle =
            (action.arguments['title']?.toString() ?? 'Project Note').trim();
        savedDocCategory = action.category;
        final rawContent = action.arguments['content']?.toString().trim();
        if (rawContent != null && rawContent.isNotEmpty) {
          savedDocContent = rawContent;
        }
        final rawAtts = action.arguments['attachments_meta'];
        if (rawAtts is List) {
          for (final item in rawAtts) {
            if (item is Map) {
              docAttachments.add(
                DocumentAttachmentRef.fromMap(Map<String, dynamic>.from(item)),
              );
            }
          }
        }
      }
    }

    if (docAttachments.isEmpty &&
        savedDocTitle != null &&
        result.bundledAttachments.isNotEmpty) {
      for (final item in result.bundledAttachments) {
        docAttachments.add(DocumentAttachmentRef.fromMap(item));
      }
    }

    final aiMsgId = const Uuid().v4();
    final resolvedAudioUrl = result.fullAudioUrl;

    final aiBubble = ChatMessage(
      id: aiMsgId,
      text: result.aiReply,
      isUser: false,
      timestamp: DateTime.now(),
      audioUrl: resolvedAudioUrl.isNotEmpty ? resolvedAudioUrl : null,
      reminderId: scheduledReminderId,
      reminderTitle: scheduledTitle,
      reminderDueAt: scheduledDueAt,
      reminderCategory: scheduledCategoryBadge,
      documentTitle: savedDocTitle,
      documentCategory: savedDocCategory,
      documentContent: savedDocContent,
      documentAttachments: docAttachments,
    );

    state = state.copyWith(
      messages: [
        ...state.messages,
        if (appendUserBubble) userBubble,
        aiBubble,
      ],
      isThinking: false,
    );

    if (autoPlayVoice && resolvedAudioUrl.isNotEmpty) {
      VoiceAudioPlayerService.instance.playUrl(
        messageId: aiMsgId,
        audioUrl: resolvedAudioUrl,
      );
    }
  }

  void _appendBotMessage(ChatMessage botMsg) {
    state = state.copyWith(
      messages: [...state.messages, botMsg],
      isThinking: false,
    );
  }
}

final pingoChatProvider =
    StateNotifierProvider<PingoChatNotifier, PingoChatState>((ref) {
  return PingoChatNotifier(ref);
});
