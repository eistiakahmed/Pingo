# Feature Spec 35: Overview KPI Grid, Schedule Calendar & Floating Bottom Dock

## Overview
Implements the professional multi-tab home architecture matching the approved reference UI while strictly preserving Pingo's zero-touch read-only reminder lifecycle, multimodal attachment staging, and Light/Dark Penguin system theme.

## Components
1. **`OverviewStatGrid`** ([overview_stat_grid.dart](file:///home/eistiak/myProjects/Pingo/apps/mobile/lib/features/home/presentation/widgets/overview_stat_grid.dart)):
   - 2×2 soft pastel-tinted KPI cards (`Today`, `Scheduled`, `Completed`, `All Tasks`) with subtle sparkline wave curves (`_SparkWavePainter`) and `›` navigation.
2. **`ScheduleCalendarView`** ([schedule_calendar_view.dart](file:///home/eistiak/myProjects/Pingo/apps/mobile/lib/features/home/presentation/widgets/schedule_calendar_view.dart)):
   - Interactive monthly grid (`Sun–Sat`) with `<` / `>` month navigation, circular selected-day highlight, colored category indicator dots, and selected-day timeline task list with `+` quick-add routing to Assistant Chat.
3. **`FloatingBottomDock`** ([floating_bottom_dock.dart](file:///home/eistiak/myProjects/Pingo/apps/mobile/lib/features/home/presentation/widgets/floating_bottom_dock.dart)):
   - Elevated rounded pill bottom dock (`Overview` | `Assistant Chat` | center `+` action | `All Tasks` | `Calendar`).
4. **Read-Only Segmented Tasks** ([pingo_home_screen.dart](file:///home/eistiak/myProjects/Pingo/apps/mobile/lib/features/home/presentation/screens/pingo_home_screen.dart)):
   - Welcome header with `penguin_avatar.png`, user display name, and notification bell badge.
   - `Scheduled (N)` / `Completed (N)` segmented pills displaying read-only `_OverviewTaskCard` items (no manual edit/delete controls).
