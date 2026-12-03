import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Thermal-receipt dashed horizontal divider motif (`DESIGN.md`).
class ReceiptDashedDivider extends StatelessWidget {
  const ReceiptDashedDivider({
    super.key,
    this.color,
    this.dashWidth = 8,
    this.dashGap = 6,
    this.height = 1,
  });

  final Color? color;
  final double dashWidth;
  final double dashGap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final strokeColor = color ?? context.appColors.borderDashed;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _DashedLinePainter(
          color: strokeColor,
          dashWidth: dashWidth,
          dashGap: dashGap,
          strokeWidth: height,
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    required this.dashWidth,
    required this.dashGap,
    required this.strokeWidth,
  });

  final Color color;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final y = size.height / 2;
    var startX = 0.0;
    while (startX < size.width) {
      final endX = (startX + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(startX, y), Offset(endX, y), paint);
      startX += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dashWidth != dashWidth ||
        oldDelegate.dashGap != dashGap ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
