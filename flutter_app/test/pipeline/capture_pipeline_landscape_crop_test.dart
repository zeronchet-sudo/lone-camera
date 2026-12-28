import 'package:flutter_test/flutter_test.dart';
import 'package:retro_cam/features/camera/capture_pipeline.dart';
import 'package:retro_cam/models/camera_definition.dart';

Map<String, dynamic> _makeCameraJson() {
  return {
    'id': 'cpm35',
    'name': 'CPM35',
    'category': 'film',
    'mode': 'photo',
    'supportsPhoto': true,
    'supportsVideo': false,
    'sensor': {
      'type': 'film_scan',
      'dynamicRange': 10.0,
      'baseNoise': 0.1,
      'colorDepth': 12,
    },
    'defaultLook': {},
    'modules': {
      'filters': [],
      'lenses': [],
      'ratios': [
        {
          'id': 'ratio_1_1',
          'label': '1:1',
          'width': 1,
          'height': 1,
          'supportsFrame': false,
        },
        {
          'id': 'ratio_2_3',
          'label': '2:3',
          'width': 2,
          'height': 3,
          'supportsFrame': false,
        },
        {
          'id': 'ratio_9_16',
          'label': '9:16',
          'width': 9,
          'height': 16,
          'supportsFrame': false,
        },
      ],
      'frames': [],
      'watermarks': {
        'presets': [],
        'editor': {},
      },
      'extras': [],
    },
    'defaultSelection': {
      'filterId': null,
      'lensId': null,
      'ratioId': 'ratio_2_3',
      'frameId': null,
      'watermarkPresetId': null,
      'extraId': null,
    },
    'uiCapabilities': {
      'enableFilter': true,
      'enableLens': true,
      'enableRatio': true,
      'enableFrame': false,
      'enableWatermark': false,
      'enableExtra': false,
    },
    'previewCapabilities': {
      'allowSmallViewport': true,
      'allowGridOverlay': true,
      'allowZoom': true,
      'allowImportImage': false,
      'allowTimer': true,
      'allowFlash': true,
    },
    'previewPolicy': {
      'enableLut': true,
      'enableTemperature': true,
      'enableContrast': true,
      'enableSaturation': true,
      'enableVignette': true,
      'enableLightLensEffect': true,
      'enableGrain': true,
      'enableBloom': true,
      'enableChromaticAberration': true,
      'enableFrameComposite': false,
      'enableWatermarkComposite': false,
      'enableHalation': true,
    },
    'exportPolicy': {
      'jpegQuality': 0.9,
      'applyRatioCrop': true,
      'applyFrameOnExport': false,
      'applyWatermarkOnExport': false,
      'preserveMetadata': true,
    },
    'videoConfig': {
      'enabled': false,
      'fpsOptions': [30],
      'resolutionOptions': ['HD'],
      'defaultFps': 30,
      'defaultResolution': 'HD',
      'supportsAudio': false,
      'videoBitrate': 8000000,
    },
    'assets': {
      'thumbnail': 'assets/thumbnails/cameras/cpm35_icon.jpg',
      'icon': 'assets/thumbnails/cameras/cpm35_icon.jpg',
    },
    'meta': {
      'version': '1.0',
      'premium': false,
      'sortOrder': 1,
      'tags': ['film'],
    },
  };
}

void main() {
  group('CapturePipeline landscape crop parity', () {
    test('1:1 ratio keeps square crop geometry on landscape source', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_1_1',
        preferLandscapeOutput: true,
      );

      expect(crop.width, 3000);
      expect(crop.height, 3000);
      expect(crop.left, 500);
      expect(crop.top, 0);
    });

    test('1:1 square output still keeps device quarter for landscape capture',
        () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final effectiveQuarter = pipeline.debugResolveEffectiveQuarter(
        canvasW: 1920,
        canvasH: 1920,
        deviceQuarter: 1,
        gpuProcessed: true,
      );

      expect(effectiveQuarter, 1);
    });

    test('2:3 ratio flips to 3:2 geometry on landscape source', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_2_3',
        preferLandscapeOutput: true,
      );

      expect(crop.width, 4000);
      expect(crop.height, closeTo(2666.67, 0.01));
      expect(crop.left, 0);
      expect(crop.top, closeTo(166.67, 0.01));
    });

    test('9:16 ratio flips to 16:9 landscape geometry after rotate', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_9_16',
        preferLandscapeOutput: true,
      );

      // 产品已统一为原生分辨率直出，不再按 1920/4096 档位降采样。
      expect(crop.width, 4000);
      expect(crop.height, 2250);
      expect(crop.width, greaterThan(crop.height));
    });

    test('low quality export no longer downscales landscape output', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_2_3',
        preferLandscapeOutput: true,
      );

      expect(CapturePipeline.kMaxDimLow, 12000);
      expect(CapturePipeline.kMaxDimLow, greaterThanOrEqualTo(crop.width));
      expect(crop.width, greaterThan(crop.height));
    });

    test('medium quality export no longer downscales landscape output', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_2_3',
        preferLandscapeOutput: true,
      );

      expect(CapturePipeline.kMaxDimMid, CapturePipeline.kMaxDimLow);
      expect(CapturePipeline.kMaxDimMid, greaterThanOrEqualTo(crop.width));
      expect(crop.width, greaterThan(crop.height));
    });

    test('high quality export keeps the native resolution ceiling', () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final crop = pipeline.debugCalcCropRect(
        4000,
        3000,
        'ratio_2_3',
        preferLandscapeOutput: true,
      );

      expect(CapturePipeline.kMaxDimHigh, CapturePipeline.kMaxDimMid);
      expect(CapturePipeline.kMaxDimHigh, greaterThanOrEqualTo(crop.width));
      expect(crop.width, greaterThan(crop.height));
    });

    test(
        'native overlay path still keeps landscape quarter when composed canvas is portrait',
        () {
      final pipeline =
          CapturePipeline(camera: CameraDefinition.fromJson(_makeCameraJson()));

      final effectiveQuarter = pipeline.debugResolveEffectiveQuarter(
        canvasW: 1575,
        canvasH: 1711,
        deviceQuarter: 1,
        gpuProcessed: true,
      );

      expect(effectiveQuarter, 1);
    });
  });
}
