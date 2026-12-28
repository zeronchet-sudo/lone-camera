// camera_registry.dart
// Central registry for all available lone cameras (17 cameras across Film, CCD, Instant).
// Each camera is loaded from its JSON asset file.

import 'package:flutter/services.dart';
import 'camera_definition.dart';

/// Metadata for a camera entry in the registry (lightweight, no full parse).
class CameraEntry {
  final String id;
  final String name;
  final String assetPath;
  final String category; // 'film' | 'ccd' | 'instant' | 'nikon'
  final String? focalLengthLabel;
  final bool premium;
  final int sortOrder;

  /// 相机图标 asset 路径（用于相机选择器和快门行）
  final String? iconPath;

  /// 样片图片 asset 路径列表（用于样片页面展示）
  final List<String> samplePhotos;

  /// 相机简短描述
  final String description;

  /// 风格标签
  final List<String> tags;

  const CameraEntry({
    required this.id,
    required this.name,
    required this.assetPath,
    required this.category,
    this.focalLengthLabel,
    this.premium = false,
    this.sortOrder = 0,
    this.iconPath,
    this.samplePhotos = const [],
    this.description = '',
    this.tags = const [],
  });
}

/// lone 默认相机排序（17 台全部免费解锁）
const List<String> kDefaultCameraOrder = [
  'lone_portra',
  'lone_gold',
  'lone_vitality',
  'lone_filmic',
  'lone_clr_portrait',
  'bw_classic',
  'cpm35',
  'u300',
  'fisheye',
  'lone_ccd_04',
  'lone_ccd_pro',
  'd_classic',
  'grd_r',
  'lone_inst_sq',
  'lone_inst_mini',
  'inst_c',
  'inst_sqc',
];

/// Widget / 快捷启动默认相机顺序。
const List<String> kWidgetLaunchCameraOrder = [
  'lone_portra',
  'lone_ccd_04',
  'lone_inst_sq',
  'lone_gold',
  'lone_ccd_pro',
  'lone_inst_mini',
];

/// lone 全量 17 台相机（4 大核心品类：胶片 6 / CCD 4 / 拍立得 4 / 尼康云创 3，全部免费）
const List<CameraEntry> kAllCameras = [
  // ── 胶片系列（Film, 8 台）──────────────────────────────────────────────────
  CameraEntry(
    id: 'lone_portra',
    name: 'PORTRA',
    assetPath: 'assets/cameras/lone_portra.json',
    category: 'film',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 10,
    iconPath: 'assets/thumbnails/cameras/fqs_icon.jpg',
    description: '清透自然、通透肤色、细腻锐度，日常人像与风景首选。',
    tags: ['胶片', '清透', '自然肤色', '锐利'],
  ),
  CameraEntry(
    id: 'lone_gold',
    name: 'GOLD',
    assetPath: 'assets/cameras/lone_gold.json',
    category: 'film',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 20,
    iconPath: 'assets/thumbnails/cameras/cpm35_icon.jpg',
    description: '晴空暖阳街拍色调、鲜活色彩与干净胶片质感。',
    tags: ['胶片', '暖金', '街拍', '鲜活'],
  ),
  CameraEntry(
    id: 'lone_vitality',
    name: 'VITALITY',
    assetPath: 'assets/cameras/lone_vitality.json',
    category: 'nikon',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 25,
    iconPath: 'assets/thumbnails/cameras/lone_portra_icon.jpg',
    description: '复刻尼康云创 VitalityFilm_Pmango：明亮奶油白、青蓝通透与亮肤锐利。',
  ),
  CameraEntry(
    id: 'lone_filmic',
    name: 'FILMIC',
    assetPath: 'assets/cameras/lone_filmic.json',
    category: 'nikon',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 28,
    iconPath: 'assets/thumbnails/cameras/lone_gold_icon.jpg',
    description: '复刻尼康云创 Filmic_Fabio：青灰蓝天、暖赭石高光与电影反差。',
  ),
  CameraEntry(
    id: 'lone_clr_portrait',
    name: 'CLR PORT',
    assetPath: 'assets/cameras/lone_clr_portrait.json',
    category: 'nikon',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 29,
    iconPath: 'assets/thumbnails/cameras/lone_portra_icon.jpg',
    description: '复刻尼康云创 ClrPortrait_Tsakai：清透冷白肤色、柔润高光与通透日系人像。',
  ),
  CameraEntry(
    id: 'bw_classic',
    name: '黑白经典',
    assetPath: 'assets/cameras/bw_classic.json',
    category: 'film',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 30,
    iconPath: 'assets/thumbnails/cameras/bw_classic_icon.jpg',
    description: '高反差 Tri-X 400 黑白银盐质感，光影锐利、情绪张力强。',
    tags: ['胶片', '黑白', '高反差', '纪实'],
  ),
  CameraEntry(
    id: 'cpm35',
    name: 'CPM35',
    assetPath: 'assets/cameras/cpm35.json',
    category: 'film',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 40,
    iconPath: 'assets/thumbnails/cameras/cpm35_icon.jpg',
    description: '经典柯达暖调家用胶片，肤色温润、颗粒自然。',
    tags: ['胶片', '柯达暖调', '日常'],
  ),
  CameraEntry(
    id: 'u300',
    name: 'U300',
    assetPath: 'assets/cameras/u300.json',
    category: 'film',
    focalLengthLabel: '32mm',
    premium: false,
    sortOrder: 70,
    iconPath: 'assets/thumbnails/cameras/u300_icon.jpg',
    description: '暖阳高饱和旅行胶片，明快通透。',
    tags: ['胶片', '旅行', '明快'],
  ),
  CameraEntry(
    id: 'fisheye',
    name: 'FISHEYE',
    assetPath: 'assets/cameras/fisheye.json',
    category: 'film',
    focalLengthLabel: '10mm',
    premium: false,
    sortOrder: 80,
    iconPath: 'assets/thumbnails/cameras/fisheye_icon.jpg',
    description: '10mm 超广角鱼眼创意视角，复古趣味畸变。',
    tags: ['胶片', '鱼眼', '广角', '创意'],
  ),

  // ── CCD 系列（CCD, 5 台）──────────────────────────────────────────────────
  CameraEntry(
    id: 'lone_ccd_04',
    name: 'CCD 04',
    assetPath: 'assets/cameras/lone_ccd_04.json',
    category: 'ccd',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 110,
    iconPath: 'assets/thumbnails/cameras/ccd_r_icon.jpg',
    description: '冷调高反差千禧数码质感，清晰锐利、直闪氛围出片。',
    tags: ['CCD', '冷调', '高反差', '直闪'],
  ),
  CameraEntry(
    id: 'lone_ccd_pro',
    name: 'CCD PRO',
    assetPath: 'assets/cameras/lone_ccd_pro.json',
    category: 'ccd',
    focalLengthLabel: '38mm',
    premium: false,
    sortOrder: 120,
    iconPath: 'assets/thumbnails/cameras/d_classic_icon.jpg',
    description: '通透暖白早期专业数码感，层次鲜明、细节扎实。',
    tags: ['CCD', '暖白', '通透', '数码'],
  ),
  CameraEntry(
    id: 'd_classic',
    name: 'D Classic',
    assetPath: 'assets/cameras/d_classic.json',
    category: 'ccd',
    focalLengthLabel: '38mm',
    premium: false,
    sortOrder: 140,
    iconPath: 'assets/thumbnails/cameras/d_classic_icon.jpg',
    description: '均衡利落的经典数码锐度，全天候扫街好用。',
    tags: ['CCD', '锐利', '均衡'],
  ),
  CameraEntry(
    id: 'grd_r',
    name: 'GRD R',
    assetPath: 'assets/cameras/grd_r.json',
    category: 'ccd',
    focalLengthLabel: '28mm',
    premium: false,
    sortOrder: 150,
    iconPath: 'assets/thumbnails/cameras/grd_r_icon.jpg',
    description: '28mm 理光街拍风，低饱和克制色彩与高锐度暗部。',
    tags: ['CCD', '28mm', '街拍', '低饱和'],
  ),

  // ── 拍立得系列（Instant, 4 台）──────────────────────────────────────────────
  CameraEntry(
    id: 'lone_inst_sq',
    name: 'INST SQ',
    assetPath: 'assets/cameras/lone_inst_sq.json',
    category: 'instant',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 210,
    iconPath: 'assets/thumbnails/cameras/inst_sq_icon.jpg',
    description: '1:1 正方形经典白边相纸，清透复古、柔和明暗。',
    tags: ['拍立得', '1:1', '白边相纸'],
  ),
  CameraEntry(
    id: 'lone_inst_mini',
    name: 'INST MINI',
    assetPath: 'assets/cameras/lone_inst_mini.json',
    category: 'instant',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 220,
    iconPath: 'assets/thumbnails/cameras/inst_c_icon.jpg',
    description: '3:4 竖版拍立得白边相纸，日系清透感。',
    tags: ['拍立得', '3:4', '日系清透'],
  ),
  CameraEntry(
    id: 'inst_c',
    name: 'INST C',
    assetPath: 'assets/cameras/inst_c.json',
    category: 'instant',
    focalLengthLabel: '60mm',
    premium: false,
    sortOrder: 230,
    iconPath: 'assets/thumbnails/cameras/inst_c_icon.jpg',
    description: '60mm 暖调宝丽来风格相纸，人像与静物柔和耐看。',
    tags: ['拍立得', '60mm', '暖调'],
  ),
  CameraEntry(
    id: 'inst_sqc',
    name: 'INST SQC',
    assetPath: 'assets/cameras/inst_sqc.json',
    category: 'instant',
    focalLengthLabel: '35mm',
    premium: false,
    sortOrder: 240,
    iconPath: 'assets/thumbnails/cameras/inst_sq_icon.jpg',
    description: '方形暖金显影感相纸，对比克制、自然怀旧。',
    tags: ['拍立得', '方形', '暖金'],
  ),
];

/// Returns cameras filtered by category ('film' | 'ccd' | 'instant').
List<CameraEntry> camerasByCategory(String category) {
  return kAllCameras.where((c) => c.category == category).toList();
}

/// Looks up a camera entry by ID. Returns null if not found.
CameraEntry? findCameraEntry(String id) {
  try {
    return kAllCameras.firstWhere((c) => c.id == id);
  } catch (_) {
    return null;
  }
}

/// Cache of already-parsed CameraDefinition objects.
final Map<String, CameraDefinition> _cameraCache = {};

/// Loads and caches a CameraDefinition from its JSON asset file.
Future<CameraDefinition> loadCameraDefinition(String cameraId) async {
  if (_cameraCache.containsKey(cameraId)) {
    return _cameraCache[cameraId]!;
  }
  final entry = findCameraEntry(cameraId);
  if (entry == null) {
    throw ArgumentError('Unknown camera id: $cameraId');
  }
  final jsonStr = await rootBundle.loadString(entry.assetPath);
  final def = CameraDefinition.fromJsonString(jsonStr);
  _cameraCache[cameraId] = def;
  return def;
}

/// Clears the in-memory camera definition cache.
void clearCameraCache() {
  _cameraCache.clear();
}

/// Backward-compatible alias for `loadCameraDefinition`.
Future<CameraDefinition> loadCamera(String cameraId) =>
    loadCameraDefinition(cameraId);
