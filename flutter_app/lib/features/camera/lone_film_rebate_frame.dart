import 'package:flutter/material.dart';

/// 胶片底片边码（Film Rebate）相框组件
/// 复刻精致暗房片窗风格：
/// - 窄黑边（上下约 5.6%，左右约 2.6%），底色 #050505
/// - 内片窗微圆角倒角（模拟 Film Gate 冲压边缘）
/// - 四角对称无衬线宽字距暖琥珀金边码（LONE 400 / 135 / ▸ YYMMDD / ▸ 135）
class LoneFilmRebateFrame extends StatelessWidget {
  final Widget child;
  final String filmLabel;
  final String filmCode;
  final String? dateCode;
  final Color edgeColor;
  final bool enabled;

  const LoneFilmRebateFrame({
    super.key,
    required this.child,
    this.filmLabel = 'LONE 400',
    this.filmCode = '135',
    this.dateCode,
    this.edgeColor = const Color(0xFFE5A558),
    this.enabled = true,
  });

  String _compactDate() {
    if (dateCode != null && dateCode!.isNotEmpty) return dateCode!;
    final now = DateTime.now();
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '$yy$mm$dd';
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    final textStyle = TextStyle(
      color: edgeColor,
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.6,
      height: 1.0,
    );

    return Container(
      color: const Color(0xFF050505),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(filmLabel, style: textStyle),
                Text(filmCode, style: textStyle),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: child,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TriangleMark(color: edgeColor, size: 7),
                    const SizedBox(width: 5),
                    Text(_compactDate(), style: textStyle),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TriangleMark(color: edgeColor, size: 7),
                    const SizedBox(width: 5),
                    Text(filmCode, style: textStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TriangleMark extends StatelessWidget {
  final Color color;
  final double size;

  const _TriangleMark({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _TrianglePainter(color),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;
  const _TrianglePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width * 0.9, size.height / 2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
