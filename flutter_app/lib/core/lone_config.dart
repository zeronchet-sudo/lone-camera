import 'package:flutter_riverpod/flutter_riverpod.dart';

/// lone 产品品牌与核心品类配置
abstract class LoneConfig {
  static const String appName = 'lone';
  static const String appTagline = '静态复古影像';

  /// 核心三大品类（与 CameraDefinition.category 对应）
  static const List<LoneCategory> coreCategories = [
    LoneCategory(id: 'film', label: '胶片', labelEn: 'FILM'),
    LoneCategory(id: 'ccd', label: 'CCD', labelEn: 'CCD'),
    LoneCategory(id: 'instant', label: '拍立得', labelEn: 'INSTANT'),
  ];

  /// 仅专注静态拍照（禁用视频录制、音视频同步、复杂全手动面板）
  static const bool photoOnlyMode = true;
}

class LoneCategory {
  final String id;
  final String label;
  final String labelEn;

  const LoneCategory({
    required this.id,
    required this.label,
    required this.labelEn,
  });
}

/// 用于底部标签切换回「相机」页时通知原生相机恢复预览，避免黑屏
final loneCameraResumeTickProvider = StateProvider<int>((ref) => 0);
