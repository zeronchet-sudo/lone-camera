import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../models/camera_registry.dart';
import '../../router/app_router.dart';
import '../camera/camera_manager_screen.dart';
import '../../widgets/lone_wordmark.dart';

/// lone「我的」页面
/// 极简列表布局：品牌标识、相机管理、基础设置、隐私政策与用户协议
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final totalCameras = kAllCameras.length;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('我的'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(0.6),
          child: Divider(height: 0.6),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              border: Border.all(color: AppTheme.hairlineColor, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LoneWordmark(height: 24),
                const SizedBox(height: 8),
                Text(
                  '胶片 · CCD · 拍立得  |  共 $totalCameras 台相机',
                  style: const TextStyle(
                    color: AppTheme.warmGray,
                    fontSize: 12,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          const _SectionLabel('相机'),
          const SizedBox(height: 8),
          _ProfileRow(
            title: '相机管理',
            trailingText: '$totalCameras 台',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CameraManagerScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 28),
          const _SectionLabel('通用'),
          const SizedBox(height: 8),
          _ProfileRow(
            title: '基础设置',
            trailingText: '快门 / 辅助线 / 镜像',
            onTap: () => context.push(AppRoutes.settings),
          ),

          const SizedBox(height: 28),
          const _SectionLabel('条款与声明'),
          const SizedBox(height: 8),
          _ProfileRow(
            title: '隐私政策',
            onTap: () => _showLegalSheet(
              context,
              title: '隐私政策',
              body: 'lone 仅申请静态拍照必需的相机与相册读写权限，不申请麦克风、录音或定位权限。'
                  '所有照片均在设备本地完成处理并直接保存至系统相册，'
                  '不会上传或分析您的私人影像内容。',
            ),
          ),
          const Divider(),
          _ProfileRow(
            title: '用户协议',
            onTap: () => _showLegalSheet(
              context,
              title: '用户协议',
              body: '感谢使用 lone。本应用为静态复古相机模拟器，'
                  '提供胶片、CCD 与拍立得三类虚拟相机，全部功能免费开放使用。',
            ),
          ),

          const SizedBox(height: 36),
          const Center(
            child: Text(
              'lone · Photo Only Edition',
              style: TextStyle(
                color: AppTheme.warmGray,
                fontSize: 10,
                letterSpacing: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLegalSheet(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.0,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close,
                        color: AppTheme.warmGray, size: 18),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 16),
              Text(
                body,
                style: const TextStyle(
                  color: AppTheme.warmGray,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.warmGray,
        fontSize: 11,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  const _ProfileRow({
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 14,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: const TextStyle(
                  color: AppTheme.warmGray,
                  fontSize: 12,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right,
              color: AppTheme.warmGray,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
