import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 出片画质模式（胶片与 CCD 适用）
enum LoneOutputQuality {
  /// 高清画质：保留原生传感器解析力与锐度
  hd,

  /// 复古画质：略微柔和锐化、适度增强颗粒/噪点与怀旧质感
  retro,
}

class LoneOutputOptionsState {
  /// 是否在胶片/CCD 成片中叠加右下角日期水印
  final bool dateWatermarkEnabled;

  /// 出片画质（高清 / 复古）
  final LoneOutputQuality quality;

  const LoneOutputOptionsState({
    this.dateWatermarkEnabled = true,
    this.quality = LoneOutputQuality.hd,
  });

  LoneOutputOptionsState copyWith({
    bool? dateWatermarkEnabled,
    LoneOutputQuality? quality,
  }) {
    return LoneOutputOptionsState(
      dateWatermarkEnabled: dateWatermarkEnabled ?? this.dateWatermarkEnabled,
      quality: quality ?? this.quality,
    );
  }

  /// 将用户的日期水印/画质选项安全合并到 Native GPU 参数 Map 中
  /// （不修改底层 Shader，仅驱动既有参数键）
  Map<String, dynamic> applyToRenderParams(
    Map<String, dynamic> baseParams, {
    required String category,
  }) {
    final merged = Map<String, dynamic>.from(baseParams);

    if (quality == LoneOutputQuality.retro) {
      if (category == 'ccd') {
        // CCD 复古模式：轻微降低锐化、略增噪点强化千禧数码感
        final currentSharpen = (merged['sharpen'] as num?)?.toDouble() ?? 0.08;
        final currentNoise = (merged['noiseAmount'] as num?)?.toDouble() ?? 0.06;
        merged['sharpen'] = (currentSharpen * 0.65).clamp(0.0, 0.25);
        merged['noiseAmount'] = (currentNoise * 1.25).clamp(0.0, 0.25);
      } else if (category == 'film') {
        // 胶片复古模式：适度增强颗粒感与柔化高光
        final currentGrain = (merged['grainAmount'] as num?)?.toDouble() ?? 0.09;
        merged['grainAmount'] = (currentGrain * 1.22).clamp(0.0, 0.30);
      }
    }

    merged['loneDateWatermarkEnabled'] = dateWatermarkEnabled;
    merged['loneOutputQuality'] = quality.name;
    return merged;
  }
}

class LoneOutputOptionsNotifier extends StateNotifier<LoneOutputOptionsState> {
  LoneOutputOptionsNotifier() : super(const LoneOutputOptionsState());

  void toggleDateWatermark() {
    state = state.copyWith(dateWatermarkEnabled: !state.dateWatermarkEnabled);
  }

  void setDateWatermark(bool enabled) {
    state = state.copyWith(dateWatermarkEnabled: enabled);
  }

  void toggleQuality() {
    state = state.copyWith(
      quality: state.quality == LoneOutputQuality.hd
          ? LoneOutputQuality.retro
          : LoneOutputQuality.hd,
    );
  }

  void setQuality(LoneOutputQuality quality) {
    state = state.copyWith(quality: quality);
  }
}

final loneOutputOptionsProvider =
    StateNotifierProvider<LoneOutputOptionsNotifier, LoneOutputOptionsState>(
  (ref) => LoneOutputOptionsNotifier(),
);
