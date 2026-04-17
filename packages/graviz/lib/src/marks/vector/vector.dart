import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

final _vectorRotateDim = Dim.of('rotate');
final _vectorSizeDim = Dim.of('size');

class VectorMark<D> extends Mark<D> {
  final bool arrow;
  final Num arrowSize;

  VectorMark({
    required super.encoders,
    super.dataProvider,
    this.arrow = true,
    this.arrowSize = const Num.percent(0.4),
    super.dash,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.expectedStyleType = StyleType.side,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.expectedCoordType = CoordType.grid,
    MarkLayout? layoutTransform,
  }) : super(
         defaultShape: const VectorShapeType(),
         layoutTransform: layoutTransform ?? const VectorLayout(),
       ) {
    for (final encoder in encoders) {
      if (encoder.dim == rotateDim || encoder.dim == sizeDim) {
        chartFactory.channelFactory.register(encoder, VectorValueChannel.new);
      }
    }
  }

  static Dim get rotateDim => _vectorRotateDim;

  static Dim get sizeDim => _vectorSizeDim;

  @override
  MarkView asView(Context context) => NormalMarkView<VectorMark>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return VectorMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      arrow: arrow,
      arrowSize: arrowSize,
      dash: dash,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      transforms: rawInputTransforms,
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => const MarkType("vector", 1);

  @override
  PaintStyle defaultNodeStyle(MarkElement node) {
    if (node is LeafElement) {
      final color = node.context.option.theme.getSeriesColor(node.datum.pickSeriesValue().index);
      return PaintStyle.stroke(strokeColor: color);
    }
    return super.defaultNodeStyle(node);
  }

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform()];
  }
}

class VectorLayout extends StaticMarkLayout {
  const VectorLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as VectorMark;
    final coord = view.coord;
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    for (final node in elementList) {
      if (node is! LeafElement || xBinding == null || yBinding == null) {
        node.clearAttr();
        continue;
      }

      final centerX = PositionPicker.pick(node.datum, view.scaleOf(mark, Dim.x), isX: true);
      final centerY = PositionPicker.pick(node.datum, view.scaleOf(mark, Dim.y), isX: false);
      final length = _pickVectorSize(node.datum);
      final rotate = _pickNumber(node.datum, VectorMark.rotateDim);
      if (centerX == null || centerY == null || length == null || rotate == null) {
        node.clearAttr();
        continue;
      }

      final angle = rotate / 180 * pi;
      final half = length / 2;
      final center = coord.pixelPosOf(xBinding, centerX, yBinding, centerY);
      final dx = half * cos(angle);
      final dy = -half * sin(angle);
      final attr = node.attr is VectorLayoutAttr ? node.attr as VectorLayoutAttr : VectorLayoutAttr();
      attr.start = Offset(center.dx - dx, center.dy - dy);
      attr.end = Offset(center.dx + dx, center.dy + dy);
      attr.arrow = mark.arrow;
      attr.arrowSize = mark.arrowSize;
      node.attr = attr;
    }
  }

  double? _pickVectorSize(Datum datum) {
    return _pickNumber(datum, VectorMark.sizeDim) ?? _pickNumber(datum, Dim.width) ?? _pickNumber(datum, Dim.height);
  }
}

class VectorLayoutAttr extends LayoutAttr {
  Offset? start;
  Offset? end;
  bool arrow = true;
  Num arrowSize = const Num.percent(0.4);

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    final from = start;
    final to = end;
    if (from == null || to == null) {
      return EmptyShape();
    }
    return VectorShape(start: from, end: to, arrow: arrow, arrowSize: arrowSize, dash: dash);
  }
}

class VectorValueChannel extends VisualChannel<double> {
  VectorValueChannel(super.encoder);

  @override
  void trackingDomainData(DiffResult<Datum> diffResult) {
    for (final v in diffResult.removeSet) {
      tracker.remove(_scaleInput(v.rowDimData(dim)));
    }

    for (final v in diffResult.oldUpdateSet) {
      tracker.remove(_scaleInput(v.rowDimData(dim)));
    }

    for (final v in diffResult.newUpdateSet) {
      tracker.add(_scaleInput(v.rowDimData(dim)));
    }

    for (final v in diffResult.addSet) {
      tracker.add(_scaleInput(v.rowDimData(dim)));
    }
  }

  @override
  double? onCreateAttr(Context context, Mark mark, Datum datum, int listIndex) {
    final raw = _scaleInput(pickChannelData(mark, datum));
    if (raw == null) {
      return null;
    }
    if (dim == VectorMark.rotateDim) {
      return parseToAttr(mark, raw);
    }
    if (encoder is ConstantEncoder && !hasExplicitScale) {
      return parseToAttr(mark, raw);
    }
    final scale = scaleOf(context, mark);
    if (scale == null) {
      return parseToAttr(mark, raw);
    }
    try {
      return parseToAttr(mark, scale.map(scaleInput(raw, scale)));
    } catch (e, s) {
      logW(e, s);
      return parseToAttr(mark, raw);
    }
  }

  @override
  double? parseToAttr(Mark mark, Object? v) {
    if (v is Size) {
      return v.shortestSide;
    }
    if (v is num) {
      return v.toDouble();
    }
    return null;
  }

  @override
  bool get forceUseScale => dim != VectorMark.rotateDim;

  @override
  List<double> defaultRangeValues(Context context, DataType? dataType) {
    if (dim == VectorMark.rotateDim) {
      return const [0, 360];
    }
    return context.option.theme.sizeRange.asList;
  }

  Object? _scaleInput(Object? value) {
    if (value is Size) {
      return value.shortestSide;
    }
    return value;
  }
}

double? _pickNumber(Datum datum, Object dim) {
  final value = datum[dim];
  if (value is num) {
    return value.toDouble();
  }
  if (value is Size) {
    return value.shortestSide;
  }
  return null;
}
