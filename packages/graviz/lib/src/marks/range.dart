import 'dart:ui';

import 'package:graviz/graviz.dart';

class RangeMark<D> extends BaseRangeMark<D> {
  RangeMark({
    required super.encoders,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.cornerRadius,
    super.dash,
    super.dataProvider,
    super.extendX = false,
    super.extendY = false,
    super.expectedStyleType = StyleType.fill,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape,
    super.expectedCoordType,
  });

  /// Y 轴水平区间背景带（自动 extendX: true）
  static RangeMark<List<Object>> bandY(
    Object min,
    Object max, {
    required Color color,
    String? coordId,
    String? scaleId,
    String? id,
    double cornerRadius = 0,
    AnimationSpec? animation,
  }) {
    return RangeMark<List<Object>>(
      id: id,
      coordId: coordId,
      extendX: true,
      cornerRadius: cornerRadius,
      animation: animation,
      dataProvider: ConstDataProvider<List<Object>>([
        [min, max],
      ]),
      encoders: [
        Encoder<List<Object>>.of(dim: Dim.y, scaleId: scaleId, accessor: (range, _) => range),
        Encoder<List<Object>>.valueOf(
          dim: Dim.style,
          value: PaintStyle.fill(fillColor: color),
        ),
      ],
    );
  }

  /// X 轴垂直区间背景带（自动 extendY: true）
  static RangeMark<List<Object>> bandX(
    Object min,
    Object max, {
    required Color color,
    String? coordId,
    String? scaleId,
    String? id,
    double cornerRadius = 0,
    AnimationSpec? animation,
  }) {
    return RangeMark<List<Object>>(
      id: id,
      coordId: coordId,
      extendY: true,
      cornerRadius: cornerRadius,
      animation: animation,
      dataProvider: ConstDataProvider<List<Object>>([
        [min, max],
      ]),
      encoders: [
        Encoder<List<Object>>.of(dim: Dim.x, scaleId: scaleId, accessor: (range, _) => range),
        Encoder<List<Object>>.valueOf(
          dim: Dim.style,
          value: PaintStyle.fill(fillColor: color),
        ),
      ],
    );
  }

  @override
  MarkView<RangeMark<D>> asView(Context context) => RangeView(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return RangeMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      cornerRadius: cornerRadius,
      dash: dash,
      extendX: extendX,
      extendY: extendY,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      transforms: rawInputTransforms,
    );
  }

  @override
  MarkType get markType => const MarkType("range", 2);
}

abstract class BaseRangeMark<D> extends Mark<D> {
  final bool extendX;
  final bool extendY;
  final double cornerRadius;

  BaseRangeMark({
    required super.encoders,
    required this.extendX,
    required this.extendY,
    this.cornerRadius = 0,
    super.dash,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.dataProvider,
    super.expectedStyleType = StyleType.fill,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape = ShapeSpec.rect,
    super.expectedCoordType = CoordType.grid,
  }) : super(layoutTransform: const RangeLayout()) {
    // 单轴区间只需编码一个位置维度，另一维度由 extendX/extendY 铺满；
    // 补一个空位置编码器，使坐标换算仍能取得该轴的 ScaleBinding。
    if (!encoders.any((e) => e.dim.isXPos)) {
      encoders.add(Encoder<D>.of(dim: Dim.x, accessor: (_, _) => null));
    }
    if (!encoders.any((e) => e.dim.isYPos)) {
      encoders.add(Encoder<D>.of(dim: Dim.y, accessor: (_, _) => null));
    }
  }

  @override
  List<MarkTransform> postInferenceTransform() {
    return const [MaybeSeriesTransform()];
  }
}

class RangeLayout extends StaticMarkLayout {
  const RangeLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as BaseRangeMark;
    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }

      final xRange = mark.extendX ? NormalizedRange.full : _rangeOf(element.datum.xList);
      final yRange = mark.extendY ? NormalizedRange.full : _rangeOf(element.datum.yList);
      if (xRange == null || yRange == null) {
        element.clearAttr();
        continue;
      }

      var attr = element.attr;
      if (attr is! NormalizedRectAttr) {
        attr = NormalizedRectAttr();
      }
      attr.left = xRange.minValue;
      attr.right = xRange.maxValue;
      attr.top = yRange.minValue;
      attr.bottom = yRange.maxValue;
      attr.corner = Corner.all(mark.cornerRadius);
      element.attr = attr;
    }
  }

  NormalizedRange? _rangeOf(List<DatumPosition> list) {
    if (list.isEmpty) {
      return null;
    }

    Normalized? min;
    Normalized? max;
    for (final position in list) {
      final extent = _extentOf(position);
      if (extent == null) {
        continue;
      }
      final start = extent.first;
      final end = extent.last;
      if (min == null || start < min) {
        min = start;
      }
      if (max == null || end > max) {
        max = end;
      }
    }

    if (min == null || max == null) {
      return null;
    }
    return NormalizedRange(min, max);
  }

  List<Normalized>? _extentOf(DatumPosition position) {
    final band = position.band;
    if (position.type.isCategory && band != null) {
      if (!band.start.isFinite || !band.end.isFinite) {
        return null;
      }
      return normalizedExtent(band.start, band.end);
    }

    final value = position.pos;
    if (!value.isFinite) {
      return null;
    }
    return [value, value];
  }
}

class RangeView<T extends BaseRangeMark> extends NormalMarkView<T> {
  RangeView(super.context, super.mark);
}
