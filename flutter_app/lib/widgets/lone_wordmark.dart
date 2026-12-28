import 'package:flutter/material.dart';

/// lone 定制几何字母标识（L-O-N-E）
/// L: 直角机身折线 | O: 光圈环 + 琥珀测光点 | N: 几何折角 | E: 开放式快门帘横杠
class LoneWordmark extends StatelessWidget {
  final double height;
  final Color color;
  final Color accentColor;

  const LoneWordmark({
    super.key,
    this.height = 18,
    this.color = const Color(0xFFF2EFE9),
    this.accentColor = const Color(0xFFE5A558),
  });

  @override
  Widget build(BuildContext context) {
    final width = height * (136 / 36);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _LoneWordmarkPainter(
          color: color,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _LoneWordmarkPainter extends CustomPainter {
  final Color color;
  final Color accentColor;

  const _LoneWordmarkPainter({
    required this.color,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 136.0;
    final sy = size.height / 36.0;
    final strokeW = 2.4 * ((sx + sy) / 2.0);

    final mainPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    final accentFill = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;

    final accentStroke = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW * 0.9
      ..strokeCap = StrokeCap.square;

    // L
    final lPath = Path()
      ..moveTo(8 * sx, 6 * sy)
      ..lineTo(8 * sx, 26 * sy)
      ..quadraticBezierTo(8 * sx, 30 * sy, 12 * sx, 30 * sy)
      ..lineTo(22 * sx, 30 * sy);
    canvas.drawPath(lPath, mainPaint);

    // O (lens ring + amber aperture core)
    canvas.drawCircle(
      Offset(48 * sx, 18 * sy),
      11.5 * ((sx + sy) / 2.0),
      mainPaint,
    );
    canvas.drawCircle(
      Offset(48 * sx, 18 * sy),
      2.8 * ((sx + sy) / 2.0),
      accentFill,
    );

    // N
    final nPath = Path()
      ..moveTo(74 * sx, 30 * sy)
      ..lineTo(74 * sx, 10 * sy)
      ..lineTo(92 * sx, 30 * sy)
      ..lineTo(92 * sx, 6 * sy);
    canvas.drawPath(nPath, mainPaint);

    // E (open shutter bars)
    final ePath = Path()
      ..moveTo(128 * sx, 7 * sy)
      ..lineTo(109 * sx, 7 * sy)
      ..lineTo(109 * sx, 29 * sy)
      ..lineTo(128 * sx, 29 * sy);
    canvas.drawPath(ePath, mainPaint);

    canvas.drawLine(
      Offset(109 * sx, 18 * sy),
      Offset(124 * sx, 18 * sy),
      accentStroke,
    );
  }

  @override
  bool shouldRepaint(covariant _LoneWordmarkPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.accentColor != accentColor;
  }
}
