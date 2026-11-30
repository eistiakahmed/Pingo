import 'package:flutter/material.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';

/// 2×2 pastel-tinted Overview KPI grid (Today, Scheduled, Done, All Tasks)
/// with subtle sparkline wave curves and clean chevron navigation.
class OverviewStatGrid extends StatelessWidget {
  final int todayCount;
  final int scheduledCount;
  final int completedCount;
  final int totalCount;
  final VoidCallback onTapToday;
  final VoidCallback onTapScheduled;
  final VoidCallback onTapCompleted;
  final VoidCallback onTapAll;

  const OverviewStatGrid({
    super.key,
    required this.todayCount,
    required this.scheduledCount,
    required this.completedCount,
    required this.totalCount,
    required this.onTapToday,
    required this.onTapScheduled,
    required this.onTapCompleted,
    required this.onTapAll,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _OverviewStatCard(
                label: 'Today',
                count: todayCount,
                bgColor: p.tintLavender,
                waveColor: p.waveLavender,
                waveVariant: 0,
                onTap: onTapToday,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _OverviewStatCard(
                label: 'Scheduled',
                count: scheduledCount,
                bgColor: p.tintPeach,
                waveColor: p.wavePeach,
                waveVariant: 1,
                onTap: onTapScheduled,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _OverviewStatCard(
                label: 'Completed',
                count: completedCount,
                bgColor: p.tintSky,
                waveColor: p.waveSky,
                waveVariant: 2,
                onTap: onTapCompleted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _OverviewStatCard(
                label: 'All Tasks',
                count: totalCount,
                bgColor: p.tintMint,
                waveColor: p.waveMint,
                waveVariant: 3,
                onTap: onTapAll,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color bgColor;
  final Color waveColor;
  final int waveVariant;
  final VoidCallback onTap;

  const _OverviewStatCard({
    required this.label,
    required this.count,
    required this.bgColor,
    required this.waveColor,
    required this.waveVariant,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: p.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 46,
                    height: 24,
                    child: CustomPaint(
                      painter: _SparkWavePainter(
                        color: waveColor,
                        variant: waveVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparkWavePainter extends CustomPainter {
  final Color color;
  final int variant;

  const _SparkWavePainter({required this.color, required this.variant});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final h = size.height;
    final w = size.width;
    final pts = switch (variant) {
      0 => [0.75, 0.85, 0.35, 0.65, 0.25, 0.80, 0.45],
      1 => [0.55, 0.30, 0.70, 0.25, 0.75, 0.35, 0.60],
      2 => [0.65, 0.40, 0.75, 0.20, 0.65, 0.45, 0.35],
      _ => [0.70, 0.50, 0.30, 0.65, 0.25, 0.55, 0.40],
    };

    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = (i / (pts.length - 1)) * w;
      final y = pts[i] * h;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = ((i - 1) / (pts.length - 1)) * w;
        final prevY = pts[i - 1] * h;
        final midX = (prevX + x) / 2;
        path.cubicTo(midX, prevY, midX, y, x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparkWavePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.variant != variant;
}
