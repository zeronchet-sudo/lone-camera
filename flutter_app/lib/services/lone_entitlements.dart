/// lone 权益定义（当前版本：全部功能与 6 台相机完全免费开放）
abstract class LoneEntitlements {
  static const Set<String> allCameraIds = {
    'lone_portra',
    'lone_gold',
    'lone_ccd_04',
    'lone_ccd_pro',
    'lone_inst_sq',
    'lone_inst_mini',
  };

  static bool isCameraUnlocked({
    required String cameraId,
    required bool isPro,
  }) => true;

  static bool canUseAllDateWatermarks(bool isPro) => true;
  static bool canUseAllLightLeaks(bool isPro) => true;
  static bool canUseAllPaperFrames(bool isPro) => true;
  static bool removesBrandWatermark(bool isPro) => true;
}
