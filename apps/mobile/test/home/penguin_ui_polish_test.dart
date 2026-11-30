import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';
import 'package:pingo_mobile/features/home/domain/chat_message.dart';
import 'package:pingo_mobile/features/home/domain/reminder_item.dart';
import 'package:pingo_mobile/features/home/presentation/screens/pingo_home_screen.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/chat_message_bubble.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/floating_bottom_dock.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/overview_stat_grid.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/read_only_task_card.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/schedule_calendar_view.dart';
import 'package:pingo_mobile/features/home/presentation/widgets/tech_canvas_background.dart';
import 'package:pingo_mobile/features/voice_capture/data/voice_command_api_service.dart';

ThemeData _testTheme(PenguinPalette p) => ThemeData(
      brightness: p.brightness,
      scaffoldBackgroundColor: p.bg,
      useMaterial3: true,
    );

void main() {
  group('Penguin Adaptive Theme & Professional UI Polish', () {
    test('PenguinPalette defines distinct matte Dark and soft Light tokens', () {
      const light = PenguinPalette.light;
      const dark = PenguinPalette.dark;

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.bg, const Color(0xFFF5F6F8));
      expect(dark.bg, const Color(0xFF0E0F12));
      expect(light.textPrimary, const Color(0xFF111216));
      expect(dark.textPrimary, const Color(0xFFFFFFFF));
      expect(light.bg, isNot(dark.bg));
    });

    testWidgets(
      'AppColors.of(context) and TechCanvasBackground adapt cleanly to Light and Dark modes with subtle doodle pattern',
      (tester) async {
        for (final palette in [PenguinPalette.light, PenguinPalette.dark]) {
          PenguinPalette? resolved;
          await tester.pumpWidget(
            MaterialApp(
              theme: _testTheme(palette),
              home: TechCanvasBackground(
                child: Builder(
                  builder: (context) {
                    resolved = AppColors.of(context);
                    return const SizedBox();
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(resolved, equals(palette));
          final coloredBox = tester.widget<ColoredBox>(
            find.descendant(
              of: find.byType(TechCanvasBackground),
              matching: find.byType(ColoredBox),
            ),
          );
          expect(coloredBox.color, palette.bg);

          final patternImage = tester.widget<Image>(
            find.descendant(
              of: find.byType(TechCanvasBackground),
              matching: find.byType(Image),
            ),
          );
          expect(patternImage.repeat, ImageRepeat.repeat);
          expect(patternImage.colorBlendMode, BlendMode.srcIn);
          expect(
            patternImage.color,
            palette.isDark
                ? TechCanvasBackground.darkStrokeColor
                : TechCanvasBackground.lightStrokeColor,
          );
        }

        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: const TechCanvasBackground(
              showPattern: false,
              child: SizedBox(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(TechCanvasBackground),
            matching: find.byType(Image),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'OverviewStatGrid renders 2x2 pastel KPI cards and triggers callbacks',
      (tester) async {
        var tappedScheduled = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: OverviewStatGrid(
                todayCount: 3,
                scheduledCount: 5,
                completedCount: 7,
                totalCount: 12,
                onTapToday: () {},
                onTapScheduled: () => tappedScheduled = true,
                onTapCompleted: () {},
                onTapAll: () {},
              ),
            ),
          ),
        );

        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Scheduled'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('All Tasks'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);

        await tester.tap(find.text('Scheduled'));
        await tester.pump();
        expect(tappedScheduled, isTrue);
      },
    );

    testWidgets(
      'ScheduleCalendarView displays month calendar and selected day tasks',
      (tester) async {
        final now = DateTime.now();
        final todayTask = ReminderItem(
          id: 'cal_1',
          title: 'Meeting with Client',
          dueAt: DateTime(now.year, now.month, now.day, 14, 0),
          category: ReminderCategory.work,
        );

        var addTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: ScheduleCalendarView(
                reminders: [todayTask],
                onAddTaskTap: () => addTapped = true,
              ),
            ),
          ),
        );

        expect(find.text("Today's Tasks"), findsOneWidget);
        expect(find.text('Meeting with Client'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pump();
        expect(addTapped, isTrue);
      },
    );

    testWidgets(
      'FloatingBottomDock routes tabs and center + button',
      (tester) async {
        int? selectedTab;
        var centerTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: FloatingBottomDock(
                currentIndex: 0,
                onSelectTab: (idx) => selectedTab = idx,
                onCenterAction: () => centerTapped = true,
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('dock_center_add_button')));
        await tester.pump();
        expect(centerTapped, isTrue);

        await tester.tap(find.byTooltip('Calendar'));
        await tester.pump();
        expect(selectedTab, 3);
      },
    );

    testWidgets(
      'StagedAttachmentPreviewCard renders visual-only 56x56 card without raw filename text',
      (tester) async {
        var removed = false;
        const item = StagedAttachmentPreviewItem(
          stagingId: 'stg_001',
          filename: 'secret_raw_prescription_2026.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 2048,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: StagedAttachmentPreviewCard(
                item: item,
                onRemove: () => removed = true,
              ),
            ),
          ),
        );

        expect(find.text('secret_raw_prescription_2026.pdf'), findsNothing);
        expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        expect(removed, isTrue);
      },
    );

    testWidgets(
      'TaskListSurface groups read-only tasks with hairline dividers and sentence-case metadata',
      (tester) async {
        final items = [
          ReminderItem(
            id: 'r1',
            title: 'Take blood pressure pill',
            dueAt: DateTime(2026, 12, 1, 21, 0),
            category: ReminderCategory.medicine,
          ),
          ReminderItem(
            id: 'r2',
            title: 'Pay DESCO bill',
            dueAt: DateTime(2026, 12, 2, 10, 0),
            category: ReminderCategory.bill,
            state: TaskLifecycleState.completed,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: TaskListSurface(items: items),
            ),
          ),
        );

        expect(find.byType(Divider), findsOneWidget);
        expect(find.text('Take blood pressure pill'), findsOneWidget);
        expect(find.text('Scheduled'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
        expect(find.textContaining('Medicine ·'), findsOneWidget);
      },
    );

    testWidgets(
      'ChatMessageBubble renders editorial prose and sentence-case category cards in Light and Dark modes',
      (tester) async {
        final userMsg = ChatMessage(
          id: 'u1',
          text: 'Remind me to pay electricity bill tomorrow at 9 AM',
          isUser: true,
          timestamp: DateTime(2026, 11, 25, 9, 0),
        );
        final botMsg = ChatMessage(
          id: 'b1',
          text: 'Scheduled your electricity bill reminder.',
          isUser: false,
          timestamp: DateTime(2026, 11, 25, 9, 0),
          reminderTitle: 'Pay electricity bill',
          reminderCategory: 'BILL',
          reminderDueAt: DateTime(2026, 11, 26, 9, 0),
        );

        for (final palette in [PenguinPalette.light, PenguinPalette.dark]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: _testTheme(palette),
              home: Scaffold(
                body: ListView(
                  children: [
                    ChatMessageBubble(message: userMsg),
                    ChatMessageBubble(message: botMsg),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text(userMsg.text), findsOneWidget);
          expect(find.text('Bill'), findsOneWidget);
          expect(find.text('Pay electricity bill'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'ChatMessageBubble renders retrieved document card with downloadable attachment button',
      (tester) async {
        final docMsg = ChatMessage(
          id: 'doc_1',
          text: 'Here is your saved pingo.pdf documentation.',
          isUser: false,
          timestamp: DateTime(2026, 12, 1, 2, 30),
          documentTitle: 'Pingo Architecture PDF',
          documentCategory: 'DOCUMENT',
          documentContent: 'Core architecture spec',
          documentAttachments: const [
            DocumentAttachmentRef(
              stagingId: 'stg_pdf_1',
              filename: 'pingo.pdf',
              mimeType: 'application/pdf',
              downloadUrl: '/api/attachments/stg_pdf_1/download',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: _testTheme(PenguinPalette.light),
            home: Scaffold(
              body: ChatMessageBubble(message: docMsg),
            ),
          ),
        );

        expect(find.text('Pingo Architecture PDF'), findsOneWidget);
        expect(find.text('pingo.pdf'), findsOneWidget);
        expect(find.byIcon(Icons.download_rounded), findsOneWidget);
      },
    );
  });
}
