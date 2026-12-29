import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/lone_config.dart';
import '../../core/theme.dart';
import '../../models/camera_registry.dart';
import '../../router/app_router.dart';
import '../../services/camera_service.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../services/shutter_sound_service.dart';
import '../../widgets/lone_wordmark.dart';
import 'camera_notifier.dart';
import 'capture_pipeline.dart';
import 'lone_watermark_renderer.dart';
import '../gallery/gallery_screen.dart';

/// lone 极简主拍摄界面（与 lone-camera.html 预览 1:1 对齐）
/// 底层完整复用原生 CameraX/AVFoundation 预览与 CapturePipeline + LoneWatermarkRenderer 导出。
class LoneCameraScreen extends ConsumerStatefulWidget {
  final String? initialCameraId;

  const LoneCameraScreen({super.key, this.initialCameraId});

  @override
  ConsumerState<LoneCameraScreen> createState() => _LoneCameraScreenState();
}

class _LoneCameraScreenState extends ConsumerState<LoneCameraScreen>
    with WidgetsBindingObserver {
  String _selectedCategory = 'film';
  bool _showFlash = false;
  String? _developingPhotoPath;
  Uint8List? _developingPhotoBytes;
  Timer? _developDismissTimer;
  int _countdown = 0;
  Timer? _countdownTimer;
  bool _importing = false;
  bool _resuming = false;
  bool _deckOpen = false;
  String _paperStyle = 'white';
  double _zoom = 1.0;
  double _ev = 0.0;
  double _flipTurns = 0.0;
  int _deviceQuarter = 0;
  StreamSubscription<AccelerometerEvent>? _accelSub;

  static const _ratioOrderByCategory = <String, List<String>>{
    'film': ['ratio_4_3', 'ratio_1_1'],
    'ccd': ['ratio_4_3', 'ratio_3_2'],
    'instant': ['ratio_1_1', 'ratio_3_4', 'ratio_4_3'],
    'nikon': ['ratio_4_3', 'ratio_1_1'],
  };

  static const _defaultZoomStops = <(String, double)>[
    ('1×', 1.00),
    ('1.5×', 1.50),
    ('2×', 2.00),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startOrientationListener();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  void _startOrientationListener() {
    _accelSub = accelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 220),
    ).listen((AccelerometerEvent event) {
      // 仰拍/俯拍保护：手机接近水平（重力主要在 Z 轴）时锁定当前方向，防止竖拍床顶/桌面时误切横屏
      if (event.z.abs() > 7.5) return;
      final absX = event.x.abs();
      final absY = event.y.abs();
      const double kPrimaryThreshold = 5.5;
      const double kDominanceRatio = 2.0;
      int newQuarter;
      if (absY > absX && absY > kPrimaryThreshold && absY > absX * kDominanceRatio) {
        newQuarter = event.y > 0 ? 0 : 2;
      } else if (absX > absY && absX > kPrimaryThreshold && absX > absY * kDominanceRatio) {
        newQuarter = event.x > 0 ? 3 : 1;
      } else {
        return;
      }
      if (newQuarter != _deviceQuarter && mounted) {
        setState(() => _deviceQuarter = newQuarter);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _countdownTimer?.cancel();
    _developDismissTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;
    final camNotifier = ref.read(cameraAppProvider.notifier);
    await camNotifier.initialize(
      initialCameraId: widget.initialCameraId ?? 'lone_portra',
    );
    if (!mounted) return;
    final activeId = ref.read(cameraAppProvider).activeCameraId;
    final entry = kAllCameras.where((c) => c.id == activeId).firstOrNull;
    if (entry != null) {
      setState(() => _selectedCategory = entry.category);
    }
    await _ensurePermissionAndInitPreview();
  }

  Future<void> _ensurePermissionAndInitPreview() async {
    if (!mounted) return;
    final status = await Permission.camera.request();
    if (!status.isGranted || !mounted) return;
    final state = ref.read(cameraAppProvider);
    final svc = ref.read(cameraServiceProvider.notifier);
    await svc.initCamera(resolution: state.previewResolutionTag);
    if (!mounted) return;
    await ref
        .read(cameraAppProvider.notifier)
        .resyncLifecycleTransaction(reason: 'loneScreenInit');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _resumePreview();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      ref.read(cameraServiceProvider.notifier).stopPreview();
    }
  }

  Future<void> _resumePreview() async {
    if (!mounted || _resuming) return;
    _resuming = true;
    final camState = ref.read(cameraAppProvider);
    final svc = ref.read(cameraServiceProvider.notifier);
    try {
      // 借鉴 CamerAwesome 状态机：切回页面先解绑旧 Surface，再短暂等待后重新初始化，避免黑屏
      await svc
          .stopPreview()
          .timeout(const Duration(milliseconds: 800), onTimeout: () {});
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      await svc
          .initCamera(resolution: camState.previewResolutionTag)
          .timeout(const Duration(seconds: 3), onTimeout: () {});
      if (!mounted) return;
      await ref
          .read(cameraAppProvider.notifier)
          .resyncLifecycleTransaction(reason: 'loneResume');
    } catch (_) {} finally {
      _resuming = false;
    }
  }

  double _ratioAspect(String? ratioId, String category) {
    switch (ratioId) {
      case 'ratio_3_2':
        return 3 / 2;
      case 'ratio_4_3':
        return 4 / 3;
      case 'ratio_1_1':
        return 1.0;
      case 'ratio_16_9':
        return 16 / 9;
      case 'ratio_3_4':
        return 3 / 4;
      default:
        return category == 'instant' ? 1.0 : 4 / 3;
    }
  }

  String _ratioLabel(String? ratioId, String category) {
    switch (ratioId) {
      case 'ratio_3_2':
        return '3:2';
      case 'ratio_4_3':
        return '4:3';
      case 'ratio_1_1':
        return '1:1';
      case 'ratio_16_9':
        return '16:9';
      case 'ratio_3_4':
        return '3:4';
      default:
        return category == 'instant' ? '1:1' : '4:3';
    }
  }

  String _qualityLabel(int level) => switch (level) {
        0 => '标清',
        1 => '清晰',
        _ => '高清',
      };

  String _soundLabel(String category, bool enabled) {
    if (!enabled) return '静音';
    return switch (category) {
      'ccd' => '电子音',
      'instant' => '吐纸声',
      _ => '机械声',
    };
  }

  Future<void> _cycleRatio(CameraAppState st) async {
    HapticFeedback.selectionClick();
    final entry = kAllCameras.where((c) => c.id == st.activeCameraId).firstOrNull;
    final category = entry?.category ?? _selectedCategory;
    final list = _ratioOrderByCategory[category] ?? ['ratio_4_3', 'ratio_1_1'];
    final idx = list.indexOf(st.activeRatioId ?? list.first);
    final next = list[(idx + 1) % list.length];
    await ref.read(cameraAppProvider.notifier).selectRatioAndSync(next);
  }

  void _toggleWatermark(CameraAppState st) {
    HapticFeedback.selectionClick();
    final notifier = ref.read(cameraAppProvider.notifier);
    final wmOn = (st.activeWatermarkId ?? '').isNotEmpty &&
        st.activeWatermarkId != 'none';
    if (wmOn) {
      notifier.selectWatermark('none');
    } else {
      final presetId = st.camera?.defaultSelection.watermarkPresetId ?? 'date_amber';
      notifier.selectWatermark(presetId == 'none' ? 'date_amber' : presetId);
    }
  }

  Future<void> _onShutterPressed(CameraAppState st) async {
    if (st.isTakingPhoto || _countdown > 0) return;
    if (st.timerSeconds > 0) {
      setState(() => _countdown = st.timerSeconds);
      _countdownTimer?.cancel();
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_countdown <= 1) {
          t.cancel();
          setState(() => _countdown = 0);
          _captureNow(st);
        } else {
          setState(() => _countdown--);
        }
      });
      return;
    }
    await _captureNow(st);
  }

  Future<void> _captureNow(CameraAppState st) async {
    HapticFeedback.mediumImpact();
    if (st.shutterSoundEnabled) {
      unawaited(ShutterSoundService.instance.play(st.activeCameraId));
    }
    setState(() => _showFlash = true);
    Future.delayed(const Duration(milliseconds: 110), () {
      if (mounted) setState(() => _showFlash = false);
    });

    final activeEntry = kAllCameras
        .where((c) => c.id == st.activeCameraId)
        .firstOrNull;
    final isInstant = activeEntry?.category == 'instant';

    final result = await ref.read(cameraAppProvider.notifier).takePhoto(deviceQuarter: _deviceQuarter);
    if (!mounted) return;
    if (result != null) {
      GalleryScreen.invalidateCache();
      if (isInstant) {
        _developDismissTimer?.cancel();
        setState(() {
          _developingPhotoPath = result.path;
          _developingPhotoBytes = result.previewBytes;
        });
        _developDismissTimer = Timer(const Duration(milliseconds: 3800), () {
          if (mounted) {
            setState(() {
              _developingPhotoPath = null;
              _developingPhotoBytes = null;
            });
          }
        });
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            '已保存至相册',
            style: TextStyle(color: AppTheme.primaryColor, fontSize: 12),
          ),
          backgroundColor: AppTheme.surfaceColor,
          duration: const Duration(milliseconds: 1100),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: const BorderSide(color: AppTheme.hairlineColor, width: 0.6),
          ),
        ),
      );
    }
  }

  Future<void> _importAndDevelop(CameraAppState st) async {
    if (_importing || st.camera == null) return;
    setState(() => _importing = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final wmOn = (st.activeWatermarkId ?? '').isNotEmpty &&
          st.activeWatermarkId != 'none';
      final pipeline = CapturePipeline(camera: st.camera!);
      final res = await pipeline.process(
        imagePath: file.path,
        selectedRatioId: st.activeRatioId ?? 'ratio_4_3',
        selectedFrameId: 'none',
        selectedWatermarkId: wmOn ? (st.activeWatermarkId ?? 'date_amber') : 'none',
        maxDimension: CapturePipeline.kMaxDimHigh,
        jpegQuality: CapturePipeline.kJpegQualityHigh,
      );
      if (res != null) {
        await PhotoManager.editor.saveImage(res.bytes, filename: 'lone_${DateTime.now().millisecondsSinceEpoch}.jpg');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已导入并处理保存至相册'),
            duration: Duration(milliseconds: 1400),
          ),
        );
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _selectCategory(String category) {
    HapticFeedback.selectionClick();
    setState(() => _selectedCategory = category);
    final list = camerasByCategory(category);
    if (list.isNotEmpty) {
      final activeId = ref.read(cameraAppProvider).activeCameraId;
      if (!list.any((c) => c.id == activeId)) {
        ref.read(cameraAppProvider.notifier).switchToCamera(list.first.id);
      }
    }
  }

  static const List<(String id, String label, Color color)> _paperOptions = [
    ('white', '暖白', Color(0xFFFAF8F4)),
    ('cream', '米黄', Color(0xFFEFE6D5)),
    ('black', '黑边', Color(0xFF161616)),
    ('gray', '雾灰', Color(0xFFDCDAD5)),
    ('sage', '鼠尾草', Color(0xFFCFD7CE)),
    ('frosted', '毛玻璃', Color(0xFFE7ECEF)),
  ];

  void _setHardwareZoom(double z) {
    HapticFeedback.selectionClick();
    setState(() => _zoom = z);
    ref.read(cameraAppProvider.notifier).setZoom(z);
    // 直接下发原生 CameraX setZoomRatio，避免节流定时器吞掉点击或切镜后状态不一致
    unawaited(ref.read(cameraServiceProvider.notifier).setZoom(z));
  }

  void _stepHardwareEv(double delta) {
    HapticFeedback.selectionClick();
    final next = ((_ev + delta).clamp(-2.0, 2.0) * 10).round() / 10;
    setState(() => _ev = next);
    ref.read(cameraAppProvider.notifier).setExposure(next);
  }

  void _showRatioPicker(CameraAppState st, String category) {
    final ratios = _ratioOrderByCategory[category] ?? _ratioOrderByCategory['film']!;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '选择画面比例',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: ratios.map((rid) {
                  final active = st.activeRatioId == rid;
                  final label = _ratioLabel(rid, category);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(cameraAppProvider.notifier).selectRatioAndSync(rid);
                      Navigator.of(ctx).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF23201B)
                            : const Color(0xFF1C1C1C),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? AppTheme.accentColor
                              : AppTheme.hairlineColor,
                        ),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: active
                              ? AppTheme.accentColor
                              : AppTheme.primaryColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBeautySheet(CameraAppState st) {
    HapticFeedback.selectionClick();
    final notifier = ref.read(cameraAppProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: AppTheme.hairlineColor, width: 0.6),
      ),
      builder: (ctx) {
        double value = st.beautyStrength;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            void apply(double v) {
              setSheetState(() => value = v);
              notifier.setBeautyStrength(v);
            }
            final presets = <(String, double)>[
              ('关', 0.0),
              ('轻', 0.30),
              ('柔', 0.55),
              ('强', 0.80),
            ];
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '美颜磨皮',
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Text(
                          '${(value * 100).round()}%',
                          style: const TextStyle(
                            color: AppTheme.accentColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: presets.map((p) {
                        final active = (value - p.$2).abs() < 0.04;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                apply(p.$2);
                              },
                              child: Container(
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: active
                                      ? AppTheme.primaryColor
                                      : AppTheme.backgroundColor,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: active
                                        ? AppTheme.primaryColor
                                        : AppTheme.hairlineColor,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  p.$1,
                                  style: TextStyle(
                                    color: active
                                        ? AppTheme.backgroundColor
                                        : AppTheme.primaryColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    SliderTheme(
                      data: SliderTheme.of(ctx).copyWith(
                        activeTrackColor: AppTheme.accentColor,
                        inactiveTrackColor: AppTheme.hairlineColor,
                        thumbColor: AppTheme.primaryColor,
                        overlayColor: const Color(0x22D9B99B),
                      ),
                      child: Slider(
                        value: value,
                        min: 0.0,
                        max: 1.0,
                        onChanged: apply,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showWatermarkSheet(CameraAppState st, bool wmOn) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '水印与画框',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(cameraAppProvider.notifier)
                            .selectWatermark('date_amber');
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: wmOn
                              ? const Color(0xFF23201B)
                              : const Color(0xFF1C1C1C),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: wmOn
                                ? AppTheme.accentColor
                                : AppTheme.hairlineColor,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '开启水印 / 边标',
                            style: TextStyle(
                              color: wmOn
                                  ? AppTheme.accentColor
                                  : AppTheme.primaryColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(cameraAppProvider.notifier)
                            .selectWatermark('none');
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: !wmOn
                              ? const Color(0xFF23201B)
                              : const Color(0xFF1C1C1C),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: !wmOn
                                ? AppTheme.accentColor
                                : AppTheme.hairlineColor,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '关闭水印',
                            style: TextStyle(
                              color: !wmOn
                                  ? AppTheme.accentColor
                                  : AppTheme.primaryColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_selectedCategory == 'instant') ...[
                const SizedBox(height: 16),
                const Text(
                  '拍立得相纸颜色',
                  style: TextStyle(color: AppTheme.warmGray, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paperOptions.map((opt) {
                    final (id, label, color) = opt;
                    final active = _paperStyle == id;
                    return GestureDetector(
                      onTap: () {
                        _selectPaperStyle(id);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xFF23201B)
                              : const Color(0xFF1C1C1C),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active
                                ? AppTheme.accentColor
                                : AppTheme.hairlineColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0x66FFFFFF),
                                  width: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: TextStyle(
                                color: active
                                    ? AppTheme.accentColor
                                    : AppTheme.primaryColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _selectPaperStyle(String style) {
    HapticFeedback.selectionClick();
    LoneWatermarkRenderer.instantPaperStyle = style;
    setState(() => _paperStyle = style);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(loneCameraResumeTickProvider, (prev, next) {
      if (!mounted || prev == next) return;
      _resumePreview();
    });

    final st = ref.watch(cameraAppProvider);
    final camSvc = ref.watch(cameraServiceProvider);
    final notifier = ref.read(cameraAppProvider.notifier);

    final activeEntry = kAllCameras
        .where((c) => c.id == st.activeCameraId)
        .firstOrNull ??
        kAllCameras.first;
    final category = activeEntry.category;
    final categoryCameras = camerasByCategory(_selectedCategory);
    final wmOn = (st.activeWatermarkId ?? '').isNotEmpty &&
        st.activeWatermarkId != 'none';
    final rawAspect = _ratioAspect(st.activeRatioId, category);
    // 以占满竖屏取景框面积为第一目标：长边永远贴合手机长边（4:3→3:4，3:2→2:3，1:1 保持不变）
    // 横拍成片仍由 deviceQuarter 控制正置输出，预览水印随手机方向原地旋转 90°。
    final aspect = rawAspect > 1.0 ? 1.0 / rawAspect : rawAspect;

    final categoryLabel = switch (category) {
      'ccd' => 'CCD',
      'instant' => '拍立得',
      'nikon' => '尼康云创',
      _ => '胶片',
    };

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Stack(
        children: [
          SafeArea(
        bottom: false,
        child: Column(
          children: [
            // ── 1. 顶部栏：L-O-N-E 标识 + 无框单色快捷按钮 ──
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: const BoxDecoration(
                color: AppTheme.backgroundColor,
                border: Border(
                  bottom: BorderSide(color: AppTheme.hairlineColor, width: 0.6),
                ),
              ),
              child: Row(
                children: [
                  const LoneWordmark(height: 17),
                  const Spacer(),
                  if (category != 'instant') ...[
                    _TopActionText(
                      label: _ratioLabel(st.activeRatioId, category),
                      onTap: () => _showRatioPicker(st, category),
                    ),
                    const SizedBox(width: 16),
                  ],
                  _TopActionText(
                    label: '水印',
                    icon: Icons.subtitles_outlined,
                    activeDot: false,
                    onTap: () => _showWatermarkSheet(st, wmOn),
                  ),
                  const SizedBox(width: 12),
                  _TopIconButton(
                    icon: st.shutterSoundEnabled
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                    active: st.shutterSoundEnabled,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.setShutterSoundEnabled(!st.shutterSoundEnabled);
                    },
                  ),
                  const SizedBox(width: 12),
                  _TopIconButton(
                    icon: st.timerSeconds > 0
                        ? Icons.timer_outlined
                        : Icons.timer_outlined,
                    badge: st.timerSeconds > 0 ? '${st.timerSeconds}s' : null,
                    active: st.timerSeconds > 0,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.cycleTimer();
                    },
                  ),
                  const SizedBox(width: 10),
                  _TopIconButton(
                    icon: st.flashMode == 'on'
                        ? Icons.flash_on_outlined
                        : st.flashMode == 'auto'
                            ? Icons.flash_auto_outlined
                            : Icons.flash_off_outlined,
                    active: st.flashMode != 'off',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.cycleFlash();
                    },
                  ),
                ],
              ),
            ),

            // ── 2. 中央取景框（带真实分类片边/白边/CCD 日期实时叠加） ──
            Expanded(
              child: Container(
                width: double.infinity,
                color: AppTheme.backgroundColor,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: _LoneFramedViewfinder(
                          cameraId: activeEntry.id,
                          category: category,
                          aspectRatio: aspect,
                          sourceAspectRatio: camSvc.previewSourceAspectRatio,
                          paperStyle: _paperStyle,
                          deviceQuarter: _deviceQuarter,
                          showWatermark: wmOn,
                          showFlash: _showFlash,
                          countdown: _countdown,
                          textureId: camSvc.isReady ? camSvc.textureId : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xCC111111),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: const Color(0x28F2EFE9),
                            width: 0.7,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (label, z) in _defaultZoomStops)
                              GestureDetector(
                                onTap: () => _setHardwareZoom(z),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: (_zoom - z).abs() < 0.05
                                        ? const Color(0xFF2E2A24)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      color: (_zoom - z).abs() < 0.05
                                          ? AppTheme.accentColor
                                          : AppTheme.warmGray,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            Container(
                              width: 1,
                              height: 14,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              color: const Color(0x30F2EFE9),
                            ),
                            GestureDetector(
                              onTap: () => _stepHardwareEv(-0.5),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '−',
                                  style: TextStyle(
                                    color: AppTheme.accentColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              'EV ${_ev > 0 ? '+' : ''}${_ev.toStringAsFixed(1)}',
                              style: const TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _stepHardwareEv(0.5),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '+',
                                  style: TextStyle(
                                    color: AppTheme.accentColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── 3. 元信息条：PORTRA · 胶片 + 翻转 / 导入 ──
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: AppTheme.backgroundColor,
                border: Border(
                  top: BorderSide(color: AppTheme.hairlineColor, width: 0.6),
                  bottom: BorderSide(color: AppTheme.hairlineColor, width: 0.6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${activeEntry.name} · $categoryLabel',
                      style: const TextStyle(
                        color: AppTheme.warmGray,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _MiniOutlineBtn(
                    label: st.beautyStrength > 0.01
                        ? '美颜 ${(st.beautyStrength * 100).round()}%'
                        : '美颜',
                    onTap: () => _showBeautySheet(st),
                  ),
                  const SizedBox(width: 8),
                  _MiniOutlineBtn(
                    label: '导入',
                    onTap: _importing ? null : () => _importAndDevelop(st),
                  ),


                ],
              ),
            ),

            // ── 4 & 5. 可折叠相机与相纸抽屉（默认收起，把空间留给取景画面） ──
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 240),
              crossFadeState: _deckOpen
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_selectedCategory == 'instant')
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 5),
                        itemCount: _paperOptions.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final (id, label, color) = _paperOptions[i];
                          final active = _paperStyle == id;
                          return GestureDetector(
                            onTap: () => _selectPaperStyle(id),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xFF23201B)
                                    : const Color(0xFF151515),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: active
                                      ? AppTheme.accentColor
                                      : AppTheme.hairlineColor,
                                  width: 0.9,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0x66FFFFFF),
                                        width: 0.6,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color: active
                                          ? AppTheme.primaryColor
                                          : AppTheme.warmGray,
                                      fontSize: 11.5,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  Container(
                    height: 42,
                    decoration: const BoxDecoration(
                      color: AppTheme.backgroundColor,
                      border: Border(
                        bottom: BorderSide(
                            color: AppTheme.hairlineColor, width: 0.6),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CategoryTab(
                          label: '胶片',
                          active: _selectedCategory == 'film',
                          onTap: () => _selectCategory('film'),
                        ),
                        const SizedBox(width: 20),
                        _CategoryTab(
                          label: 'CCD',
                          active: _selectedCategory == 'ccd',
                          onTap: () => _selectCategory('ccd'),
                        ),
                        const SizedBox(width: 20),
                        _CategoryTab(
                          label: '拍立得',
                          active: _selectedCategory == 'instant',
                          onTap: () => _selectCategory('instant'),
                        ),
                        const SizedBox(width: 20),
                        _CategoryTab(
                          label: '尼康云创',
                          active: _selectedCategory == 'nikon',
                          onTap: () => _selectCategory('nikon'),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      itemCount: categoryCameras.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final camEntry = categoryCameras[i];
                        return SizedBox(
                          width: categoryCameras.length <= 2
                              ? (MediaQuery.of(context).size.width - 42) / 2
                              : 152,
                          child: _LoneCameraCard(
                            entry: camEntry,
                            isActive: st.activeCameraId == camEntry.id,
                            subtitle: _cameraSubtitle(camEntry),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              notifier.switchToCamera(camEntry.id);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // ── 6. 快门行：作品 | 双环快门 | 音效 ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _flipTurns += 0.5);
                      notifier.flipCamera();
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.surfaceColor,
                        border: Border.all(
                          color: AppTheme.hairlineColor,
                          width: 0.9,
                        ),
                      ),
                      child: Center(
                        child: AnimatedRotation(
                          turns: _flipTurns,
                          duration: const Duration(milliseconds: 340),
                          curve: Curves.easeOutCubic,
                          child: CustomPaint(
                            size: const Size(24, 24),
                            painter: _LoneFlipLensPainter(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _onShutterPressed(st),
                    child: Container(
                      width: 68,
                      height: 68,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.primaryColor,
                          width: 1.8,
                        ),
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 100),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: st.isTakingPhoto
                              ? AppTheme.accentColor
                              : AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ),
                  _MiniOutlineBtn(
                    label: _deckOpen ? '收起 ▾' : '滤镜',
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _deckOpen = !_deckOpen);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
          ),
          if (_developingPhotoPath != null)
            Positioned.fill(
              child: _InstantDevelopOverlay(
                imagePath: _developingPhotoPath!,
                previewBytes: _developingPhotoBytes,
                paperStyle: _paperStyle,
                onDismiss: () {
                  _developDismissTimer?.cancel();
                  if (mounted) {
                    setState(() {
                      _developingPhotoPath = null;
                      _developingPhotoBytes = null;
                    });
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  String _cameraSubtitle(CameraEntry entry) {
    return switch (entry.category) {
      'film' => '胶片',
      'ccd' => 'CCD',
      'instant' => '拍立得',
      'nikon' => '尼康云创',
      _ => entry.category,
    };
  }
}

class _TopActionText extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool activeDot;
  final VoidCallback onTap;

  const _TopActionText({
    required this.label,
    this.icon,
    this.activeDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, color: AppTheme.primaryColor, size: 14),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 12,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: activeDot ? AppTheme.accentColor : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopIconButton extends StatelessWidget {
  final IconData icon;
  final String? badge;
  final bool active;
  final VoidCallback onTap;

  const _TopIconButton({
    required this.icon,
    this.badge,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.accentColor : AppTheme.primaryColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: color, size: 18),
          if (badge != null)
            Positioned(
              right: -7,
              bottom: -6,
              child: Text(
                badge!,
                style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniOutlineBtn extends StatelessWidget {
  final String label;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const _MiniOutlineBtn({
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0x14F2EFE9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x28F2EFE9), width: 0.8),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppTheme.primaryColor,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppTheme.primaryColor : Colors.transparent,
              width: 1.6,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppTheme.primaryColor : AppTheme.warmGray,
            fontSize: 13,
            fontWeight: active ? FontWeight.w500 : FontWeight.w400,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

class _LoneCameraCard extends StatelessWidget {
  final CameraEntry entry;
  final bool isActive;
  final String subtitle;
  final VoidCallback onTap;

  const _LoneCameraCard({
    required this.entry,
    required this.isActive,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? AppTheme.primaryColor : AppTheme.hairlineColor,
            width: isActive ? 1.1 : 0.7,
          ),
        ),
        child: Center(
          child: Text(
            entry.name,
            style: TextStyle(
              color: isActive ? AppTheme.primaryColor : const Color(0xFFB8B3AA),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

class _InstantDevelopOverlay extends StatefulWidget {
  final String imagePath;
  final Uint8List? previewBytes;
  final String paperStyle;
  final VoidCallback onDismiss;

  const _InstantDevelopOverlay({
    required this.imagePath,
    this.previewBytes,
    required this.paperStyle,
    required this.onDismiss,
  });

  @override
  State<_InstantDevelopOverlay> createState() => _InstantDevelopOverlayState();
}

class _InstantDevelopOverlayState extends State<_InstantDevelopOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _slide;
  late final Animation<double> _veilOpacity;
  late final Animation<double> _imgOpacity;
  bool _animStarted = false;
  Uint8List? _bytes;
  bool _loadFailed = false;

  String get _cleanPath => widget.imagePath.startsWith('file://')
      ? Uri.parse(widget.imagePath).toFilePath()
      : widget.imagePath;

  void _loadPhotoBytes() {
    if (widget.previewBytes != null && widget.previewBytes!.isNotEmpty) {
      _bytes = widget.previewBytes;
      return;
    }
    try {
      final f = File(_cleanPath);
      if (f.existsSync()) {
        final data = f.readAsBytesSync();
        if (data.isNotEmpty) {
          _bytes = data;
          return;
        }
      }
      _loadFailed = true;
    } catch (_) {
      _loadFailed = true;
    }
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _slide = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.22, curve: Curves.easeOutCubic),
    );
    _veilOpacity = Tween<double>(begin: 0.96, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.10, 0.95, curve: Curves.easeInOut),
      ),
    );
    _imgOpacity = Tween<double>(begin: 0.08, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.10, 0.92, curve: Curves.easeOut),
      ),
    );
    _loadPhotoBytes();
    // 兜底：若 350ms 内帧回调尚未触发，也强制启动动画，避免卡死
    Future.delayed(const Duration(milliseconds: 350), _startAnimOnce);
  }

  void _startAnimOnce() {
    if (!mounted || _animStarted) return;
    _animStarted = true;
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = LoneWatermarkRenderer.instantBgColor(widget.paperStyle);
    return GestureDetector(
      onTap: widget.onDismiss,
      child: Container(
        color: const Color(0xD80A0A0A),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, child) {
            final done = _ctrl.value >= 0.96;
            return Transform.translate(
              offset: Offset(0, (1.0 - _slide.value) * 68),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 34),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x99000000),
                            blurRadius: 28,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Stack(
                          children: [
                            Opacity(
                              opacity: _imgOpacity.value,
                              child: _bytes != null
                                  ? Image.memory(
                                      _bytes!,
                                      cacheWidth: 960,
                                      fit: BoxFit.contain,
                                      gaplessPlayback: true,
                                      frameBuilder: (ctx, img, frame, sync) {
                                        if (frame != null || sync) {
                                          WidgetsBinding.instance.addPostFrameCallback(
                                            (_) => _startAnimOnce(),
                                          );
                                        }
                                        return img;
                                      },
                                      errorBuilder: (_, __, ___) => const SizedBox(
                                        width: 220,
                                        height: 220,
                                        child: ColoredBox(
                                          color: Color(0xFF2B2620),
                                          child: Center(
                                            child: Text('已保存至相册', style: TextStyle(color: Color(0xFFD8D4CC), fontSize: 12)),
                                          ),
                                        ),
                                      ),
                                    )
                                  : SizedBox(
                                      width: 220,
                                      height: 220,
                                      child: ColoredBox(
                                        color: const Color(0xFF2B2620),
                                        child: Center(
                                          child: Text(
                                            _loadFailed ? '已保存至相册' : '加载中...',
                                            style: const TextStyle(color: Color(0xFFD8D4CC), fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: _veilOpacity.value,
                                  child: const ColoredBox(color: Color(0xFF1F1B16)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    done ? '显影完成 · 已保存至相册' : '正在显影...',
                    style: TextStyle(
                      color: done ? AppTheme.primaryColor : AppTheme.warmGray,
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoneFramedViewfinder extends StatelessWidget {
  final String cameraId;
  final String category;
  final double aspectRatio;
  final double sourceAspectRatio;
  final String paperStyle;
  final int deviceQuarter;
  final bool showWatermark;
  final bool showFlash;
  final int countdown;
  final int? textureId;

  const _LoneFramedViewfinder({
    required this.cameraId,
    required this.category,
    required this.aspectRatio,
    required this.sourceAspectRatio,
    required this.paperStyle,
    required this.deviceQuarter,
    required this.showWatermark,
    required this.showFlash,
    required this.countdown,
    required this.textureId,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final yyyy = now.year.toString();
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mi = now.minute.toString().padLeft(2, '0');

    final liveView = Stack(
      fit: StackFit.expand,
      children: [
        if (textureId != null)
          Builder(
            builder: (_) {
              // 使用传感器真实宽高比 previewSourceAspectRatio 渲染 Texture，杜绝拉伸与畸变
              final safeSrc = (sourceAspectRatio.isFinite &&
                      sourceAspectRatio > 0.2 &&
                      sourceAspectRatio < 5.0)
                  ? sourceAspectRatio
                  : aspectRatio;
              return FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: safeSrc >= 1 ? 1080 : 1080 * safeSrc,
                  height: safeSrc >= 1 ? 1080 / safeSrc : 1080,
                  child: Texture(textureId: textureId!),
                ),
              );
            },
          )
        else
          Container(
            color: const Color(0xFF141414),
            child: const Center(
              child: Text(
                '正在开启取景…',
                style: TextStyle(color: AppTheme.warmGray, fontSize: 12),
              ),
            ),
          ),
        // CCD 实时数码日期叠加（随手机横竖握持原地旋转）
        if (category == 'ccd' && showWatermark)
          Positioned(
            right: deviceQuarter == 3 ? null : 12,
            left: deviceQuarter == 3 ? 12 : null,
            bottom: deviceQuarter == 1 ? null : 10,
            top: deviceQuarter == 1 ? 10 : null,
            child: RotatedBox(
              quarterTurns: deviceQuarter == 3 ? 1 : (deviceQuarter == 1 ? 3 : 0),
              child: Text(
                cameraId == 'lone_ccd_04'
                    ? '$yyyy/$mm/$dd $hh:$mi'
                    : '$yyyy.$mm.$dd',
                style: TextStyle(
                  color: cameraId == 'lone_ccd_04'
                      ? const Color(0xFF9EE7FF)
                      : const Color(0xFFFFD966),
                  fontSize: 12,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  shadows: const [
                    Shadow(color: Color(0xE6000000), offset: Offset(1, 1)),
                    Shadow(color: Color(0xE6000000), offset: Offset(-1, -1)),
                  ],
                ),
              ),
            ),
          ),
        if (countdown > 0)
          Center(
            child: Text(
              '$countdown',
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 64,
                fontWeight: FontWeight.w300,
              ),
            ),
          ),
        if (showFlash) Container(color: Colors.white.withOpacity(0.75)),
      ],
    );

    if (category == 'film') {
      final stock = cameraId == 'lone_portra' ? 'LONE 400' : cameraId == 'lone_gold' ? 'LONE 200' : cameraId.toUpperCase().replaceAll('_', ' ');
      final fmt = (aspectRatio > 0.9 && aspectRatio < 1.12) ? '120' : '135';
      final isLand = deviceQuarter == 1 || deviceQuarter == 3;
      final qTurns = deviceQuarter == 3 ? 1 : 3;
      return AspectRatio(
        aspectRatio: aspectRatio * 0.94,
        child: Container(
          padding: isLand
              ? const EdgeInsets.symmetric(horizontal: 6, vertical: 8)
              : const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
          decoration: BoxDecoration(
            color: const Color(0xFF050505),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x28F2EFE9), width: 0.7),
          ),
          child: isLand
              ? Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: showWatermark
                          ? RotatedBox(
                              quarterTurns: qTurns,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(deviceQuarter == 3 ? '▸ $yy$mm$dd' : stock, style: _rebateStyle),
                                  Text(deviceQuarter == 3 ? '▸ $fmt' : fmt, style: _rebateStyle),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: liveView,
                      ),
                    ),
                    SizedBox(
                      width: 18,
                      child: showWatermark
                          ? RotatedBox(
                              quarterTurns: qTurns,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(deviceQuarter == 3 ? stock : '▸ $yy$mm$dd', style: _rebateStyle),
                                  Text(deviceQuarter == 3 ? fmt : '▸ $fmt', style: _rebateStyle),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      height: 16,
                      child: showWatermark
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(stock, style: _rebateStyle),
                                Text(fmt, style: _rebateStyle),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: liveView,
                      ),
                    ),
                    SizedBox(
                      height: 16,
                      child: showWatermark
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('▸ $yy$mm$dd', style: _rebateStyle),
                                Text('▸ $fmt', style: _rebateStyle),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
        ),
      );
    }

    if (category == 'instant') {
      final isSq = cameraId == 'lone_inst_sq' || cameraId == 'inst_sqc';
      final camTag =
          cameraId.toUpperCase().replaceAll('LONE_', '').replaceAll('_', ' ');
      final label = isSq ? '$camTag · $yyyy.$mm.$dd' : '$camTag · $yy.$mm.$dd';
      final paperBg = LoneWatermarkRenderer.instantBgColor(paperStyle);
      final paperInk = LoneWatermarkRenderer.instantInkColor(paperStyle);
      return AspectRatio(
        aspectRatio: isSq ? 0.84 : 0.68,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          decoration: BoxDecoration(
            color: paperBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: paperStyle == 'black'
                          ? const Color(0x28FFFFFF)
                          : const Color(0x1F000000),
                      width: 0.8,
                    ),
                  ),
                  child: liveView,
                ),
              ),
              SizedBox(
                height: isSq ? 42 : 48,
                child: Center(
                  child: showWatermark
                      ? Text(
                          label,
                          style: TextStyle(
                            color: paperInk,
                            fontSize: 11,
                            fontStyle: isSq ? FontStyle.italic : FontStyle.normal,
                            fontWeight: isSq ? FontWeight.w400 : FontWeight.w300,
                            letterSpacing: 1.2,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: liveView,
    );
  }

  static const _rebateStyle = TextStyle(
    color: Color(0xFFE5A558),
    fontSize: 9,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.3,
  );
}


/// lone 定制极简翻转镜头图标（双弧形旋转环 + 中心琥珀色光圈点）
class _LoneFlipLensPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.36;
    final stroke = Paint()
      ..color = AppTheme.primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final rect = Rect.fromCircle(center: c, radius: r);
    // Upper arc (left -> top -> right)
    canvas.drawArc(rect, -2.55, 2.05, false, stroke);
    // Lower arc (right -> bottom -> left)
    canvas.drawArc(rect, 0.59, 2.05, false, stroke);

    // Subtle directional arrow tips on right & left
    final tipR = Offset(c.dx + r * 0.87, c.dy - r * 0.49);
    final arrowR = Path()
      ..moveTo(tipR.dx - 4.2, tipR.dy - 0.8)
      ..lineTo(tipR.dx + 0.4, tipR.dy + 0.6)
      ..lineTo(tipR.dx - 0.6, tipR.dy - 4.4);
    canvas.drawPath(arrowR, stroke);

    final tipL = Offset(c.dx - r * 0.87, c.dy + r * 0.49);
    final arrowL = Path()
      ..moveTo(tipL.dx + 4.2, tipL.dy + 0.8)
      ..lineTo(tipL.dx - 0.4, tipL.dy - 0.6)
      ..lineTo(tipL.dx + 0.6, tipL.dy + 4.4);
    canvas.drawPath(arrowL, stroke);

    // Center subtle amber lens dot (matches L-O-N-E wordmark accent!)
    canvas.drawCircle(c, 2.3, Paint()..color = AppTheme.accentColor);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
