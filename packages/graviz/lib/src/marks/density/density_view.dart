import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class DensityLayout extends StaticMarkLayout {
  /// 密度峰值占用分类 band 或并列槽位的宽度比例。
  final double? bandWidthRatio;

  const DensityLayout({this.bandWidthRatio})
    : assert(bandWidthRatio == null || (bandWidthRatio > 0 && bandWidthRatio <= 1));

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as DensityMark;
    final dataCount = elementList.whereType<LeafElement>().length;
    if (dataCount <= 0) {
      return;
    }

    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }

      final datum = element.datum;
      final band = _bandOf(datum);
      final x = band == null
          ? PositionPicker.pick(datum, view.scaleOf(mark, Dim.x), isX: true)
          : (band.begin + band.end) / 2;
      final yList = _pickYList(datum);
      final sizeList = _pickSizeList(mark, element.datum, yList.length);
      if (x == null || yList.isEmpty || sizeList == null) {
        element.clearAttr();
        continue;
      }

      var attr = element.attr;
      if (attr is! DensityLayoutAttr) {
        attr = DensityLayoutAttr();
      }
      var widthScale = 1 / dataCount;
      if (bandWidthRatio case final ratio? when band != null) {
        final peak = sizeList.reduce(math.max);
        if (peak > 0) widthScale = band.range.abs() * ratio / (2 * peak);
      }
      attr.points = _buildPoints(x: x, yList: yList, sizeList: sizeList, widthScale: widthScale);
      element.attr = attr;
    }
  }

  NormalizedRange? _bandOf(Datum datum) {
    final positions = datum.xList;
    final band = positions.firstOrNull?.band;
    if (band == null) return null;
    // DodgeTransform 保留原 band，并将位置列表替换为槽位的两个端点。
    if (positions.length == 2 && positions.last.band == band && positions.first.pos != positions.last.pos) {
      return NormalizedRange(positions.first.pos, positions.last.pos);
    }
    return NormalizedRange(band.start, band.end);
  }

  List<Normalized> _pickYList(Datum datum) {
    return datum.yList.map((item) => item.pos).where((item) => item.isFinite).toList();
  }

  List<double>? _pickSizeList(DensityMark mark, Datum datum, int count) {
    final source = _pickRawSizes(mark, datum);
    if (source != null) {
      return List<double>.generate(count, (i) => i < source.length ? source[i] : source.last);
    }

    final raw = datum.width ?? datum.height;
    if (raw == null || !raw.isFinite) {
      return null;
    }
    return List<double>.filled(count, raw);
  }

  List<double>? _pickRawSizes(DensityMark mark, Datum datum) {
    final raw = datum.rowDimData(mark.kdeTransform.densityField);
    if (raw == null) {
      return null;
    }

    final values = flattenList(raw)
        .whereType<num>()
        .map((item) => item.toDouble())
        .where((item) => item.isFinite)
        .toList();
    return values.isEmpty ? null : values;
  }

  List<NormalizedOffset> _buildPoints({
    required Normalized x,
    required List<Normalized> yList,
    required List<double> sizeList,
    required double widthScale,
  }) {
    final right = <NormalizedOffset>[];
    final left = <NormalizedOffset>[];
    for (var i = 0; i < yList.length; i++) {
      final y = yList[i];
      final size = sizeList[i];
      final halfWidth = Normalized(size.isFinite ? size * widthScale : 0);
      right.add(NormalizedOffset(x + halfWidth, y));
      left.add(NormalizedOffset(x - halfWidth, y));
    }
    return [...right, ...left.reversed];
  }
}

class DensityView extends NormalMarkView<DensityMark> {
  DensityView(super.context, super.mark);
}

class DensityLayoutAttr extends LayoutAttr {
  static const ShapeSpec defaultShape = _DensityShapeSpec();

  List<NormalizedOffset> points = const [];

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) async {
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null || points.length < 3) {
      return EmptyShape();
    }

    final coord = view.coord;
    final path = Path();
    Rect? bounds;
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final offset = coord.pixelPosOf(xBinding, point.x, yBinding, point.y);

      bounds = bounds == null
          ? Rect.fromLTWH(offset.dx, offset.dy, 0, 0)
          : bounds.expandToInclude(Rect.fromLTWH(offset.dx, offset.dy, 0, 0));

      if (i == 0) {
        path.moveTo(offset.dx, offset.dy);
      } else {
        path.lineTo(offset.dx, offset.dy);
      }
    }
    path.close();

    final shape = await chartFactory.createShape(
      view,
      shapeType,
      _DensityShapeDesc(
        path: path,
        element: element,
        boundary: RectBoundary.fromRect(bounds ?? Rect.zero),
        dash: dash,
        lineStyle: lineStyle,
      ),
    );
    return shape ?? (PathShape(path, true)..dash = dash);
  }
}

final class _DensityShapeDesc extends ShapeDesc {
  final Path path;

  const _DensityShapeDesc({
    required this.path,
    required super.element,
    required super.boundary,
    super.dash,
    super.lineStyle,
  });
}

final class _DensityShapeSpec extends ShapeSpec {
  const _DensityShapeSpec() : super('density');

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    if (desc is! _DensityShapeDesc) return EmptyShape();
    return PathShape(desc.path, true)..dash = desc.dash;
  }
}
