# Feature Spec 36 — Adaptive Doodle Canvas Pattern

## Overview
Adds a subtle, WhatsApp-style line-art doodle wallpaper pattern to `TechCanvasBackground` while keeping Light Mode (`#F5F6F8` / `#FFFFFF` cards) crisp, readable, and properly balanced.

## Asset Processing
- Source: User-provided dark doodle wallpaper.
- Output: `apps/mobile/assets/images/doodle_pattern.png` (`940x513` RGBA).
- Outer screenshot margins were cropped and background luminance was mapped to `alpha = 0` with pure-white (`#FFFFFF`) anti-aliased strokes so runtime `BlendMode.srcIn` tinting produces zero dark background bleed on white/light surfaces.

## Adaptive Palette Tokens
- **Light Mode (`PenguinPalette.light`)**:
  - Base canvas: `Theme.of(context).scaffoldBackgroundColor` (`#F5F6F8`).
  - Stroke tint: `Color.fromRGBO(17, 18, 22, 0.055)` (subtle etched graphite watermark).
- **Dark Mode (`PenguinPalette.dark`)**:
  - Base canvas: `Theme.of(context).scaffoldBackgroundColor` (`#0E0F12`).
  - Stroke tint: `Color.fromRGBO(255, 255, 255, 0.045)`.

## Widget API
- `TechCanvasBackground({Key? key, required Widget child, bool showPattern = true})`
- Backward-compatible with `pingo_home_screen.dart`, `pingo_login_screen.dart`, and `pingo_signup_screen.dart`.
