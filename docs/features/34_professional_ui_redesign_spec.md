# Feature Spec 34: De-Boxed Professional Penguin UI Redesign

## Overview
Eliminates AI-template visual patterns (nested bordered boxes, all-caps candy pills, decorative header dots, and boxed assistant replies) across Pingo's active Flutter screens while preserving every backend contract, zero-touch task lifecycle rule, and Light/Dark Penguin palette token.

## Design Decisions
1. **De-Boxed Grouping (`TaskListSurface`)**:
   - Replaced stacked bordered task cards with one clean tonal surface (`p.card`) and inset `1px` hairline dividers (`Divider(height: 1, indent: 36, endIndent: 16)`).
   - Replaced nested bordered metric tiles in *Task & usage progress* with open tabular statistics separated by a single vertical hairline divider.
2. **Sentence-Case Category Metadata (`ReminderCategory.displayLabel`)**:
   - Replaced ALL-CAPS translucent pill badges (`MEDICINE`, `BILL`) with clean sentence-case metadata (`Medicine · 9:00 PM, 1 Dec`) paired with a single `7px` semantic indicator dot.
3. **Editorial Assistant Stream (`ChatMessageBubble`)**:
   - User prompts sit inside a quiet borderless tonal pill (`p.surface`, `20px` radius).
   - Assistant replies render directly on the clean canvas as open prose, reserving compact borderless tonal cards (`p.card`, `16px` radius) strictly for structured tools (Voice Note player, Scheduled Reminder slip, Document slip, Completed Alert).
4. **Clean Chrome & Tonal Form Inputs**:
   - Removed the decorative status dot next to `"Pingo"` in the top bar and replaced the bordered Chat pill with a standard `IconButton`.
   - Auth inputs (`PingoLoginScreen`, `PingoSignupScreen`) use borderless `p.surface` tonal fills, applying borders only on focus or validation error.
