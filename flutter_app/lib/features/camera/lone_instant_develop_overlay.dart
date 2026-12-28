import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// 拍立得「显影渐亮」预览动画覆盖层（仅 UI 动效，不阻塞原图保存速度）
/// 模拟相纸从暗褐色乳剂层逐渐显影至清晰影像的复古质感。
class LoneInstantDevelopOverlay extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final VoidCallback? onCompleted;

  const LoneInstantDevelopOverlay({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 2200),
    this.onCompleted,
  });

  @override
  State<LoneInstantDevelopOverlay> createState() =>
      _LoneInstantDevelopOverlayState();
}

class _LoneInstantDevelopOverlayState extends State<LoneInstantDevelopOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacityAnim;
  late final Animation<double> _veilAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    // 图像本身从暗淡逐渐浮现（EaseOutCubic 模拟前快后慢的化学显影曲线）
    _opacityAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.05, 0.95, curve: Curves.easeOutCubic),
    );

    // 乳剂层暖褐遮罩从 0.88 逐渐消退至 0.0
    _veilAnim = Tween<double>(begin: 0.88, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeInOut),
      ),
    );

    _controller.forward().whenComplete(() {
      if (mounted) widget.onCompleted?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          fit: StackFit.passthrough,
          children: [
            Opacity(
              opacity: 0.15 + 0.85 * _opacityAnim.value,
              child: child,
            ),
            if (_veilAnim.value > 0.005)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: const Color(0xFF1F1B16)
                        .withValues(alpha: _veilAnim.value),
                  ),
                ),
              ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// 极简拍立得显影状态提示标签（可选叠加在预览底部）
class LoneDevelopStatusBadge extends StatelessWidget {
  final bool isDeveloping;

  const LoneDevelopStatusBadge({
    super.key,
    required this.isDeveloping,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDeveloping) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xCC0A0A0A),
        border: Border.all(color: AppTheme.hairlineColor, width: 0.6),
      ),
      child: const Text(
        '显影中…',
        style: TextStyle(
          color: AppTheme.primaryColor,
          fontSize: 10,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
