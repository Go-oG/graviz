import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show BoxFit;
import 'package:graviz/graviz.dart';

const _colors = [Color(0x006356EE), Color(0x904B40E8), Color(0xD25DB8F5), Color(0xEF73FA4C), Color(0xFFF4FB31), Color(0xFFFF8A12), Color(0xFFFF2208)];

final _ramp = [for (var i = 0; i < 256; i++) const RgbInterpolator().lerp(_colors, i / 255)];

const heatmapResolution = [128, 86];

typedef _HeatmapRaster = ({Uint8List pixels, int width, int height});

/// 让 Graviz 排布热力层，把核密度网格作为一张平滑采样的图像绘制
Mark heatmapLayer({
  required DataProvider<Map<String, Object?>> source,
  required KdeDensityTransform density,
  String? coordId,
  ({ScaleSpec x, ScaleSpec y})? axes,
  double opacity = 1,
  double peakFraction = 1,
}) {
  return RectMark<_HeatmapRaster>(
    coordId: coordId,
    dataProvider: TransformDataProvider(
      source: source,
      idGetter: (_) => 'heatmap',
      converter: (rows) async {
        final samples = await density.transform(rows);
        return samples.isEmpty ? [] : [_rasterize(samples, density, opacity, peakFraction)];
      },
    ),
    encoders: [
      if (axes != null) ...[
        Encoder.valueOf(dim: Dim.x, value: axes.x.domains.first, scale: axes.x),
        Encoder.valueOf(dim: Dim.y, value: axes.y.domains.first, scale: axes.y),
      ],
    ],
    xFun: (Object? _, int _) => Num.zero,
    x1Fun: (Object? _, int _) => Num.percent(1),
    yFun: (Object? _, int _) => Num.zero,
    y1Fun: (Object? _, int _) => Num.percent(1),
    tileCache: false,
    shapeBuilder: (_, _, desc) async {
      final raster = desc.datum?.origin as _HeatmapRaster;
      final image = Completer<Image>();
      decodeImageFromPixels(raster.pixels, raster.width, raster.height, PixelFormat.rgba8888, image.complete);
      return ImageShape(image: await image.future, position: desc.boundary.asRect, fit: BoxFit.fill, filterQuality: FilterQuality.medium, disposeImage: true);
    },
  );
}

_HeatmapRaster _rasterize(List<Map<String, Object?>> samples, KdeDensityTransform density, double opacity, double peakFraction) {
  final [width, height] = density.steps;
  final values = [for (final sample in samples) (sample[density.densityField] as num).toDouble()];
  final peak = values.reduce(math.max) * peakFraction;
  final pixels = Uint8List(width * height * 4);
  if (peak > 0) {
    for (var x = 0; x < width; x++) {
      for (var y = 0; y < height; y++) {
        final intensity = math.sqrt((values[x * height + y] / peak).clamp(0, 1));
        final color = _ramp[(intensity * 255).round()];
        final alpha = color.a * opacity;
        final offset = ((height - 1 - y) * width + x) * 4;
        // rgba8888 使用预乘 alpha，第一行对应坐标系的最大 y 值。
        pixels[offset] = (color.r * alpha * 255).round();
        pixels[offset + 1] = (color.g * alpha * 255).round();
        pixels[offset + 2] = (color.b * alpha * 255).round();
        pixels[offset + 3] = (alpha * 255).round();
      }
    }
  }
  return (pixels: pixels, width: width, height: height);
}
