import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../../core/network/providers.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/screens/pingo_login_screen.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../voice_capture/data/voice_command_api_service.dart';
import '../../domain/chat_message.dart';
import '../../domain/reminder_item.dart';
import '../state/home_reminder_provider.dart';
import '../state/pingo_chat_provider.dart';
import '../widgets/chat_message_bubble.dart';
import '../widgets/date_separator_chip.dart';
import '../widgets/floating_bottom_dock.dart';
import '../widgets/overview_stat_grid.dart';
import '../widgets/read_only_task_card.dart';
import '../widgets/schedule_calendar_view.dart';
import '../widgets/tech_canvas_background.dart';
import '../widgets/typing_indicator_widget.dart';

/// Pingo Home Shell:
/// - Tab 0: Overview (Welcome header + Bell badge, 2×2 pastel KPI grid, segmented Tasks)
/// - Tab 1: Assistant Chat (Editorial prose + multimodal composer + 56×56 staged cards)
/// - Tab 2: All Tasks (Grouped Scheduled & Completed lists)
/// - Tab 3: Calendar (Month grid with category dots + selected-day timeline)
class PingoHomeScreen extends ConsumerStatefulWidget {
  const PingoHomeScreen({super.key});

  @override
  ConsumerState<PingoHomeScreen> createState() => _PingoHomeScreenState();
}

class _PingoHomeScreenState extends ConsumerState<PingoHomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final ImagePicker _imagePicker = ImagePicker();

  int _activeTab = 0;
  bool _showCompletedTab = false;
  bool _hasInputText = false;
  bool _isVoiceRecording = false;
  String? _activeRecordingPath;
  Timer? _recTimer;
  Duration _recElapsed = Duration.zero;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inputController.addListener(_onInputChanged);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.instance.initialize();
      await NotificationService.instance.ensureReminderPermissions();
    });
  }

  void _onInputChanged() {
    final nextHasText = _inputController.text.trim().isNotEmpty;
    if (nextHasText != _hasInputText && mounted) {
      setState(() => _hasInputText = nextHasText);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recTimer?.cancel();
    _audioRecorder.dispose();
    _pulseController.dispose();
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(pingoChatProvider.notifier).reconcileTriggeredRemindersOnResume();
      _pullSyncOnResumeIfAuthenticated();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      ref.read(pingoChatProvider.notifier).suspendServices();
      _cancelHoldRecording();
    }
  }

  Future<void> _pullSyncOnResumeIfAuthenticated() async {
    if (await LocalStorageService.instance.isExplicitlyAuthenticated()) {
      final syncApi = ref.read(syncApiServiceProvider);
      await ref.read(homeReminderProvider.notifier).pullFromServer(syncApi);
    }
  }

  Future<void> _cancelHoldRecording() async {
    _recTimer?.cancel();
    _recTimer = null;
    _pulseController.stop();
    try {
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }
    } catch (_) {}
    final stalePath = _activeRecordingPath;
    _activeRecordingPath = null;
    if (stalePath != null) {
      try {
        final f = File(stalePath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    if (mounted && _isVoiceRecording) {
      setState(() {
        _isVoiceRecording = false;
        _recElapsed = Duration.zero;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _handleSend() {
    final trimmed = _inputController.text.trim();
    final staged = ref.read(pingoChatProvider).stagedAttachments;
    if (trimmed.isEmpty && staged.isEmpty) return;

    HapticFeedback.lightImpact();
    setState(() => _activeTab = 1);
    _inputController.clear();
    ref.read(pingoChatProvider.notifier).sendMessage(trimmed);
    _scrollToBottom();
  }

  void _selectTab(int tab) {
    HapticFeedback.selectionClick();
    setState(() => _activeTab = tab);
  }

  Future<void> _stageDocumentOrImage() async {
    HapticFeedback.lightImpact();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'png',
          'jpg',
          'jpeg',
          'webp',
          'gif',
          'pdf',
          'txt',
          'md',
          'csv',
          'json',
          'doc',
          'docx',
        ],
        allowMultiple: false,
      );

      if (result != null &&
          result.files.isNotEmpty &&
          result.files.first.path != null) {
        final ok = await ref
            .read(pingoChatProvider.notifier)
            .stageAttachmentForComposer(result.files.first.path!);
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not stage attachment. Check connection and file type.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('[PingoHomeScreen] File staging error: $e');
    }
  }

  Future<void> _capturePhotoAndStage() async {
    HapticFeedback.lightImpact();
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (photo == null) return;

      final ok = await ref
          .read(pingoChatProvider.notifier)
          .stageAttachmentForComposer(photo.path);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not stage captured photo. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('[PingoHomeScreen] Camera capture staging error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera unavailable or permission denied.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _startHoldRecording() async {
    if (_isVoiceRecording) return;
    HapticFeedback.mediumImpact();

    final hasPerm = await _audioRecorder.hasPermission();
    if (!hasPerm) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Microphone permission is required to record voice notes.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final outPath =
          '${tempDir.path}/pingo_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: outPath,
      );

      if (!mounted) return;
      setState(() {
        _activeTab = 1;
        _isVoiceRecording = true;
        _activeRecordingPath = outPath;
        _recElapsed = Duration.zero;
      });
      _pulseController.repeat(reverse: true);
      _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _recElapsed += const Duration(seconds: 1));
        }
      });
    } catch (e) {
      debugPrint('[PingoHomeScreen] Hold-to-record start error: $e');
      await _cancelHoldRecording();
    }
  }

  Future<void> _finishHoldRecordingAndSend() async {
    if (!_isVoiceRecording) return;
    HapticFeedback.lightImpact();

    _recTimer?.cancel();
    _recTimer = null;
    _pulseController.stop();

    String? recordedPath;
    try {
      recordedPath = await _audioRecorder.stop();
    } catch (e) {
      debugPrint('[PingoHomeScreen] Hold-to-record stop error: $e');
    }

    final finalPath = recordedPath ?? _activeRecordingPath;
    final elapsed = _recElapsed;
    _activeRecordingPath = null;

    if (mounted) {
      setState(() {
        _isVoiceRecording = false;
        _recElapsed = Duration.zero;
      });
    }

    if (finalPath == null || elapsed.inMilliseconds < 400) {
      if (finalPath != null) {
        try {
          final f = File(finalPath);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hold the microphone button to record a voice note'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    await ref.read(pingoChatProvider.notifier).sendVoiceCommandFile(finalPath);
    _scrollToBottom();
  }

  String _formatRecTimer(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _resolveUserDisplayName(AuthState authState) {
    final name = authState.userName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final email = authState.userEmail?.trim() ?? '';
    if (email.contains('@')) return email.split('@').first;
    return authState.isGuest ? 'Guest User' : 'Pingo User';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final authState = ref.watch(authProvider);
    final chatState = ref.watch(pingoChatProvider);
    final reminderState = ref.watch(homeReminderProvider);
    final messageItems = _buildMessageItems(chatState.messages);

    return PopScope(
      canPop: _activeTab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _activeTab != 0) {
          _selectTab(0);
        }
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: TechCanvasBackground(
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    if (_activeTab == 1)
                      _buildAssistantTopBar(p)
                    else if (_activeTab == 2)
                      _buildSimpleTopBar(p, 'All tasks'),
                    Expanded(
                      child: switch (_activeTab) {
                        0 => _buildOverviewTab(p, authState, reminderState),
                        1 => _buildChatStream(p, chatState, messageItems),
                        2 => _buildAllTasksTab(p, reminderState),
                        _ => ScheduleCalendarView(
                            reminders: reminderState.reminders,
                            onAddTaskTap: () => _selectTab(1),
                          ),
                      },
                    ),
                    if (_activeTab == 1) _buildComposer(p, chatState),
                  ],
                ),
                if (_activeTab != 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: FloatingBottomDock(
                      currentIndex: _activeTab,
                      onSelectTab: _selectTab,
                      onCenterAction: () => _selectTab(1),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ───────── TAB 0: OVERVIEW (MATCHING REFERENCE SCREENSHOT) ─────────

  Widget _buildOverviewTab(
    PenguinPalette p,
    AuthState authState,
    HomeReminderState reminderState,
  ) {
    final now = DateTime.now();
    final scheduledList = reminderState.scheduledReminders
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final completedList = reminderState.completedReminders
      ..sort((a, b) => b.dueAt.compareTo(a.dueAt));

    final todayCount = reminderState.reminders
        .where(
          (r) =>
              r.dueAt.year == now.year &&
              r.dueAt.month == now.month &&
              r.dueAt.day == now.day,
        )
        .length;

    final displayedList = _showCompletedTab ? completedList : scheduledList;

    return ListView(
      key: const ValueKey('home_usage_dashboard'),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 104),
      children: [
        // Welcome Header + Notification Bell
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFADEAFF),
                border: Border.all(color: p.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/penguin_avatar.png',
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: p.textMuted,
                    ),
                  ),
                  Text(
                    _resolveUserDisplayName(authState),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  key: const ValueKey('see_all_tasks_button'),
                  tooltip: 'View scheduled tasks',
                  onPressed: () => _selectTab(3),
                  style: IconButton.styleFrom(
                    backgroundColor: p.card,
                    side: BorderSide(color: p.border, width: 1),
                    minimumSize: const Size(42, 42),
                  ),
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: p.textPrimary,
                    size: 20,
                  ),
                ),
                if (scheduledList.isNotEmpty)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${scheduledList.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: p.onAccent,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: p.textSecondary,
                size: 20,
              ),
              color: p.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'auth_action',
                  child: Row(
                    children: [
                      Icon(
                        authState.isAuthenticated
                            ? Icons.logout_rounded
                            : Icons.person_outline_rounded,
                        size: 18,
                        color: p.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        authState.isAuthenticated
                            ? 'Sign out (${authState.userEmail ?? ""})'
                            : 'Sign in / Account',
                        style: TextStyle(fontSize: 14, color: p.textPrimary),
                      ),
                    ],
                  ),
                ),
              ],
              onSelected: (value) async {
                if (value == 'auth_action') {
                  HapticFeedback.selectionClick();
                  await ref.read(authProvider.notifier).logout();
                  if (mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => const PingoLoginScreen(),
                      ),
                      (route) => false,
                    );
                  }
                }
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Overview Header + Filter Pill
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Overview',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            InkWell(
              onTap: () => _selectTab(3),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'This Week',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: p.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // 2×2 Pastel KPI Grid
        OverviewStatGrid(
          todayCount: todayCount,
          scheduledCount: scheduledList.length,
          completedCount: completedList.length,
          totalCount: reminderState.reminders.length,
          onTapToday: () => _selectTab(3),
          onTapScheduled: () {
            setState(() => _showCompletedTab = false);
          },
          onTapCompleted: () {
            setState(() => _showCompletedTab = true);
          },
          onTapAll: () => _selectTab(2),
        ),

        const SizedBox(height: 22),

        // Tasks Section + Segmented Filter Pills
        Text(
          'Tasks',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            _SegmentPill(
              label: 'Scheduled (${scheduledList.length})',
              isActive: !_showCompletedTab,
              onTap: () => setState(() => _showCompletedTab = false),
            ),
            const SizedBox(width: 8),
            _SegmentPill(
              label: 'Completed (${completedList.length})',
              isActive: _showCompletedTab,
              onTap: () => setState(() => _showCompletedTab = true),
            ),
          ],
        ),

        const SizedBox(height: 14),

        if (displayedList.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 26,
                  color: p.success,
                ),
                const SizedBox(height: 8),
                Text(
                  _showCompletedTab ? 'No completed tasks yet' : 'All caught up',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + below to schedule a task or save a note with Pingo.',
                  style: TextStyle(fontSize: 12.5, color: p.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          ...displayedList.take(8).map((item) => _OverviewTaskCard(item: item)),
      ],
    );
  }

  // ───────── TAB 2: ALL TASKS ─────────

  Widget _buildAllTasksTab(
    PenguinPalette p,
    HomeReminderState reminderState,
  ) {
    final scheduled = reminderState.scheduledReminders
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final completed = reminderState.completedReminders
      ..sort((a, b) => b.dueAt.compareTo(a.dueAt));

    if (scheduled.isEmpty && completed.isEmpty) {
      return Center(
        child: Text(
          'No tasks yet',
          style: TextStyle(fontSize: 15, color: p.textMuted),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 104),
      children: [
        if (scheduled.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Scheduled · ${scheduled.length}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ),
          TaskListSurface(items: scheduled),
          const SizedBox(height: 20),
        ],
        if (completed.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Completed · ${completed.length}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ),
          TaskListSurface(items: completed.take(20).toList()),
        ],
      ],
    );
  }

  // ───────── TAB 1: EDITORIAL ASSISTANT STREAM ─────────

  Widget _buildAssistantTopBar(PenguinPalette p) {
    return Container(
      height: 54,
      padding: const EdgeInsets.only(left: 8, right: 12),
      color: p.bg,
      child: Row(
        children: [
          IconButton(
            onPressed: () => _selectTab(0),
            tooltip: 'Back to overview',
            icon: Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFADEAFF),
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/penguin_avatar.png',
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Pingo Assistant',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleTopBar(PenguinPalette p, String title) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  Widget _buildChatStream(
    PenguinPalette p,
    PingoChatState chatState,
    List<Widget> messageItems,
  ) {
    if (chatState.messages.isEmpty && !chatState.isThinking) {
      return Center(
        key: const ValueKey('empty_chat_prompt'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFADEAFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/images/penguin_avatar.png',
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Ask a question, attach a file, or hold the mic to speak',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const ValueKey('chat_interface_list'),
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        ...messageItems,
        if (chatState.isThinking)
          const TypingIndicatorWidget(statusText: 'Pingo is thinking'),
      ],
    );
  }

  List<Widget> _buildMessageItems(List<ChatMessage> messages) {
    final items = <Widget>[];
    DateTime? lastDay;

    for (final msg in messages) {
      final day = DateTime(
        msg.timestamp.year,
        msg.timestamp.month,
        msg.timestamp.day,
      );
      if (lastDay == null || day != lastDay) {
        items.add(DateSeparatorChip(date: msg.timestamp, isBangla: false));
        lastDay = day;
      }
      items.add(ChatMessageBubble(message: msg));
    }
    return items;
  }

  // ───────── CLEAN TONAL COMPOSER ─────────

  Widget _buildComposer(PenguinPalette p, PingoChatState chatState) {
    final canSend =
        (_hasInputText || chatState.stagedAttachments.isNotEmpty) &&
            !_isVoiceRecording &&
            !chatState.isStagingAttachment;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(24),
          border: _isVoiceRecording
              ? Border.all(color: p.danger, width: 1.5)
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (chatState.stagedAttachments.isNotEmpty ||
                chatState.isStagingAttachment)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...chatState.stagedAttachments.map(
                        (item) => StagedAttachmentPreviewCard(
                          key: ValueKey('staged_card_${item.stagingId}'),
                          item: item,
                          onRemove: () {
                            ref
                                .read(pingoChatProvider.notifier)
                                .removeStagedPreview(item.stagingId);
                          },
                        ),
                      ),
                      if (chatState.isStagingAttachment)
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (_isVoiceRecording) ...[
                  const SizedBox(width: 10),
                  FadeTransition(
                    opacity: Tween<double>(begin: 0.35, end: 1.0).animate(
                      CurvedAnimation(
                        parent: _pulseController,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.danger,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatRecTimer(_recElapsed),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Recording... release to send',
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ] else ...[
                  IconButton(
                    tooltip: 'Attach file or image',
                    onPressed: _stageDocumentOrImage,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.attach_file_rounded,
                      color: p.textSecondary,
                      size: 20,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Capture photo',
                    onPressed: _capturePhotoAndStage,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.camera_alt_outlined,
                      color: p.textSecondary,
                      size: 20,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      onSubmitted: (_) => _handleSend(),
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.send,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        height: 1.4,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        hintText: chatState.stagedAttachments.isNotEmpty
                            ? 'Add instructions or hold mic...'
                            : 'Ask or schedule...',
                        hintStyle: TextStyle(
                          color: p.textMuted,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w400,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                if (canSend)
                  GestureDetector(
                    onTap: _handleSend,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.primaryFill,
                      ),
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        color: p.onPrimaryFill,
                        size: 20,
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Hold the microphone button to record & send',
                          ),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    onLongPressStart: (_) => _startHoldRecording(),
                    onLongPressEnd: (_) => _finishHoldRecordingAndSend(),
                    onLongPressCancel: () => _cancelHoldRecording(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      width: _isVoiceRecording ? 44 : 40,
                      height: _isVoiceRecording ? 44 : 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isVoiceRecording ? p.danger : p.accent,
                      ),
                      child: Icon(
                        Icons.mic_rounded,
                        color: _isVoiceRecording ? Colors.white : p.onAccent,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? p.primaryFill : p.card,
          borderRadius: BorderRadius.circular(999),
          border: isActive ? null : Border.all(color: p.border, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isActive ? p.onPrimaryFill : p.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Read-only task card matching the Overview card style in the reference image
/// (date pill top-left, bold title, category dot + label + lifecycle state).
class _OverviewTaskCard extends StatelessWidget {
  final ReminderItem item;

  const _OverviewTaskCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final catColor = categoryBadgeColor(item.category, isDark: p.isDark);
    final dateStr = DateFormat('d MMM yyyy').format(item.dueAt);
    final timeStr = DateFormat.jm().format(item.dueAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: p.brandViolet,
                ),
                const SizedBox(width: 6),
                Text(
                  '$dateStr · $timeStr',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            item.title,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: item.isDone ? p.textMuted : p.textPrimary,
              decoration: item.isDone ? TextDecoration.lineThrough : null,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: catColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                item.category.displayLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(width: 16),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.isDone ? p.success : p.accent,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                item.isDone ? 'Completed' : 'Scheduled',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: item.isDone ? p.success : p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Visual-only 56×56 rounded preview card for a staged composer attachment.
class StagedAttachmentPreviewCard extends StatelessWidget {
  final StagedAttachmentPreviewItem item;
  final VoidCallback onRemove;

  const StagedAttachmentPreviewCard({
    super.key,
    required this.item,
    required this.onRemove,
  });

  IconData _fileIconForMime(String mimeType) {
    final lower = mimeType.toLowerCase();
    if (lower.contains('pdf')) return Icons.picture_as_pdf_outlined;
    if (lower.startsWith('image/')) return Icons.image_outlined;
    return Icons.description_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    final hasLocalImage = item.isImage &&
        item.localPath != null &&
        File(item.localPath!).existsSync();

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: SizedBox(
        width: 56,
        height: 56,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasLocalImage
                  ? Image.file(
                      File(item.localPath!),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    )
                  : Center(
                      child: Icon(
                        _fileIconForMime(item.mimeType),
                        size: 24,
                        color: p.accent,
                      ),
                    ),
            ),
            Positioned(
              top: -4,
              right: -4,
              child: Semantics(
                button: true,
                label: 'Remove staged attachment',
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: p.primaryFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.card, width: 1.5),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 12,
                      color: p.onPrimaryFill,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
