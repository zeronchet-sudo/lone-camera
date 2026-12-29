import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// lone 专属分类成片水印与画框渲染器
/// 在原生 GPU 调色导出后直接叠加，保证 Android / iOS 双端成片与预览完全一致。
class LoneWatermarkRenderer {
  const LoneWatermarkRenderer._();

  /// 当前选中的拍立得相纸颜色：white | cream | black | gray | sage | frosted
  static String instantPaperStyle = 'white';

  static const Set<String> _filmIds = {
    'lone_portra', 'lone_gold', 'bw_classic', 'cpm35', 'u300', 'fisheye',
  };
  static const Set<String> _ccdIds = {
    'lone_ccd_04', 'lone_ccd_pro', 'd_classic', 'grd_r',
  };
  static const Set<String> _instantIds = {
    'lone_inst_sq', 'lone_inst_mini', 'inst_c', 'inst_sqc',
  };

  static bool isLoneCamera(String cameraId) =>
      _filmIds.contains(cameraId) || _ccdIds.contains(cameraId) || _instantIds.contains(cameraId);

  static Color instantBgColor(String style) => switch (style) {
        'cream' => const Color(0xFFEFE6D5),
        'black' => const Color(0xFF161616),
        'gray' => const Color(0xFFDCDAD5),
        'sage' => const Color(0xFFCFD7CE),
        'frosted' => const Color(0xFFEBECE9),
        _ => const Color(0xFFFAF8F4),
      };

  static Color instantInkColor(String style) => switch (style) {
        'black' => const Color(0xFFE8E3D9),
        'sage' => const Color(0xFF3E4A42),
        'cream' => const Color(0xFF5C4E3E),
        _ => const Color(0xFF3A3732),
      };

  static Future<Uint8List> applyToJpeg({
    required Uint8List inputBytes,
    required String cameraId,
    required bool showDateText,
    required int jpegQuality,
    bool hasExistingFrame = false,
    DateTime? timestamp,
  }) async {
    if (!isLoneCamera(cameraId)) return inputBytes;
    // 无日期水印的 CCD 不需加框，直接返回原始 JPEG，避免一次多余的有损重编码
    if (!showDateText && _ccdIds.contains(cameraId)) return inputBytes;
    final now = timestamp ?? DateTime.now();

    final codec = await ui.instantiateImageCodec(inputBytes);
    final frame = await codec.getNextFrame();
    final src = frame.image;
    final double w = src.width.toDouble();
    final double h = src.height.toDouble();

    final isFilm = _filmIds.contains(cameraId);
    final isCcd = _ccdIds.contains(cameraId);
    final isInstant = _instantIds.contains(cameraId);

    final recorder = ui.PictureRecorder();
    double outW = w;
    double outH = h;

    if (isFilm) {
      // 胶片暗黑片边 + 圆角片门 + 暖琥珀等宽/无衬线边码
      final double sidePad = (w * 0.026).roundToDouble();
      final double topPad = (h * 0.056).roundToDouble();
      final double botPad = (h * 0.056).roundToDouble();
      outW = w + sidePad * 2;
      outH = h + topPad + botPad;

      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));
      canvas.drawRect(
        Rect.fromLTWH(0, 0, outW, outH),
        Paint()..color = const Color(0xFF000000),
      );

      final gateRect = Rect.fromLTWH(sidePad, topPad, w, h);
      final double radius = (w < h ? w : h) * 0.028;
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(gateRect, Radius.circular(radius)),
      );
      canvas.drawImage(src, Offset(sidePad, topPad), Paint());
      canvas.restore();

      if (showDateText) {
        final stock = cameraId == 'lone_portra' ? 'LONE 400' : cameraId == 'lone_gold' ? 'LONE 200' : cameraId == 'bw_classic' ? 'LONE BW 400' : 'LONE ${cameraId.toUpperCase().replaceAll('_', ' ')}';
        final ratio = w / h;
        final fmt = (ratio > 0.9 && ratio < 1.12) ? '120' : '135';
        final yy = (now.year % 100).toString().padLeft(2, '0');
        final mm = now.month.toString().padLeft(2, '0');
        final dd = now.day.toString().padLeft(2, '0');

        final double fs = (topPad * 0.40).clamp(12.0, 96.0);
        final style = TextStyle(
          color: const Color(0xFFE5A558),
          fontSize: fs,
          fontWeight: FontWeight.w500,
          letterSpacing: fs * 0.14,
          height: 1.0,
        );

        _paintText(canvas, stock, style, Offset(sidePad + fs * 0.35, (topPad - fs) / 2), alignRight: false);
        _paintText(canvas, fmt, style, Offset(outW - sidePad - fs * 0.35, (topPad - fs) / 2), alignRight: true);
        _paintText(
          canvas,
          '▸ $yy$mm$dd',
          style,
          Offset(sidePad + fs * 0.35, topPad + h + (botPad - fs) / 2),
          alignRight: false,
        );
        _paintText(
          canvas,
          '▸ $fmt',
          style,
          Offset(outW - sidePad - fs * 0.35, topPad + h + (botPad - fs) / 2),
          alignRight: true,
        );
      }
    } else if (isCcd) {
      // CCD 无边框 + 画面内硬边等宽数码日期（无红晕）
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));
      canvas.drawImage(src, Offset.zero, Paint());

      if (showDateText) {
        final yyyy = now.year.toString();
        final mm = now.month.toString().padLeft(2, '0');
        final dd = now.day.toString().padLeft(2, '0');
        final hh = now.hour.toString().padLeft(2, '0');
        final mi = now.minute.toString().padLeft(2, '0');

        final isCool = cameraId == 'lone_ccd_04' || cameraId == 'grd_r';
        final dateStr = isCool ? '$yyyy/$mm/$dd $hh:$mi' : '$yyyy.$mm.$dd';
        final textColor = isCool ? const Color(0xFF9EE7FF) : const Color(0xFFFFD966);
        final double fs = (w * 0.032).clamp(14.0, 110.0);

        final tp = TextPainter(
          text: TextSpan(
            text: dateStr,
            style: TextStyle(
              color: textColor,
              fontSize: fs,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              letterSpacing: fs * 0.06,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final dx = w - tp.width - w * 0.045;
        final dy = h - tp.height - h * 0.042;

        // 1px 硬边深色描边保证亮暗背景都清晰可读
        final strokeTp = TextPainter(
          text: TextSpan(
            text: dateStr,
            style: TextStyle(
              fontSize: fs,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              letterSpacing: fs * 0.06,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = (fs * 0.10).clamp(1.2, 5.0)
                ..color = const Color(0xD90A0A0A),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        strokeTp.paint(canvas, Offset(dx, dy));
        tp.paint(canvas, Offset(dx, dy));
      }
    } else if (isInstant && hasExistingFrame) {
      // 已有原厂纹理相纸框（如 INST C / INST SQC）：不再套第二层外边框，
      // 仅在开启水印时把日期型号压在原相纸框底部留白内。
      if (!showDateText) {
        src.dispose();
        return inputBytes;
      }
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));
      canvas.drawImage(src, Offset.zero, Paint());

      final yyyy = now.year.toString();
      final yy = (now.year % 100).toString().padLeft(2, '0');
      final mm = now.month.toString().padLeft(2, '0');
      final dd = now.day.toString().padLeft(2, '0');
      final isSq = cameraId == 'lone_inst_sq' || cameraId == 'inst_sqc';
      final camTag = cameraId.toUpperCase().replaceAll('LONE_', '').replaceAll('_', ' ');
      final label = isSq ? '$camTag · $yyyy.$mm.$dd' : '$camTag · $yy.$mm.$dd';
      final double chinH = h * (isSq ? 0.145 : 0.165);
      final double fs = (chinH * 0.20).clamp(12.0, 68.0);
      final ink = instantInkColor(instantPaperStyle);

      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: ink,
            fontSize: fs,
            fontStyle: isSq ? FontStyle.italic : FontStyle.normal,
            fontWeight: isSq ? FontWeight.w400 : FontWeight.w300,
            fontFamily: isSq ? 'serif' : null,
            letterSpacing: fs * 0.10,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final dx = (outW - tp.width) / 2;
      final dy = outH - chinH * 0.56 - tp.height / 2;
      tp.paint(canvas, Offset(dx, dy));
    } else if (isInstant) {
      // 拍立得暖白哑光相纸宽底边（仅用于无原厂 PNG 框的 lone_inst_sq / lone_inst_mini）
      final double sidePad = (w * 0.052).roundToDouble();
      final double topPad = (w * 0.052).roundToDouble();
      final double botPad =
          (h * ((cameraId == 'lone_inst_mini' || cameraId == 'inst_c') ? 0.21 : 0.17)).roundToDouble();
      outW = w + sidePad * 2;
      outH = h + topPad + botPad;

      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outW, outH));
      final bg = instantBgColor(instantPaperStyle);
      final ink = instantInkColor(instantPaperStyle);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, outW, outH),
        instantPaperStyle == 'frosted'
            ? (Paint()
              ..shader = ui.Gradient.linear(
                Offset.zero,
                Offset(outW, outH),
                const [Color(0xFFE7ECEF), Color(0xFFF2EFEA), Color(0xFFDFE5E8)],
                const [0.0, 0.5, 1.0],
              ))
            : (Paint()..color = bg),
      );
      canvas.drawImage(src, Offset(sidePad, topPad), Paint());

      // 内框极细暗线模拟真实相纸窗口压边（黑边相纸改用浅白细线）
      canvas.drawRect(
        Rect.fromLTWH(sidePad, topPad, w, h),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = instantPaperStyle == 'black'
              ? const Color(0x24FFFFFF)
              : const Color(0x1F000000),
      );

      if (showDateText) {
        final yyyy = now.year.toString();
        final yy = (now.year % 100).toString().padLeft(2, '0');
        final mm = now.month.toString().padLeft(2, '0');
        final dd = now.day.toString().padLeft(2, '0');
        final isSq = cameraId == 'lone_inst_sq' || cameraId == 'inst_sqc';
        final camTag = cameraId.toUpperCase().replaceAll('LONE_', '').replaceAll('_', ' ');
        final label = isSq ? '$camTag · $yyyy.$mm.$dd' : '$camTag · $yy.$mm.$dd';
        final double fs = (botPad * 0.21).clamp(13.0, 84.0);

        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: ink,
              fontSize: fs,
              fontStyle: isSq ? FontStyle.italic : FontStyle.normal,
              fontWeight: isSq ? FontWeight.w400 : FontWeight.w300,
              fontFamily: isSq ? 'serif' : null,
              letterSpacing: fs * 0.10,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final dx = (outW - tp.width) / 2;
        final dy = topPad + h + (botPad - tp.height) / 2;
        tp.paint(canvas, Offset(dx, dy));
      }
    }

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(outW.round(), outH.round());
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
    src.dispose();
    rendered.dispose();

    if (byteData == null) return inputBytes;
    final raw = img.Image.fromBytes(
      width: outW.round(),
      height: outH.round(),
      bytes: byteData.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    return Uint8List.fromList(img.encodeJpg(raw, quality: jpegQuality));
  }

  static void _paintText(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset anchor, {
    required bool alignRight,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final x = alignRight ? anchor.dx - tp.width : anchor.dx;
    tp.paint(canvas, Offset(x, anchor.dy));
  }
}
