import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class ConnectorMark<D> extends PointMark<D> {
  final bool endMarker;
  final double connectLength1;
  final double offsetX;
  final double offsetY;
  final double? sourceOffsetX;
  final double? sourceOffsetY;
  final double? targetOffsetX;
  final double? targetOffsetY;

  ConnectorMark({
    required super.encoders,
    required super.dataProvider,
    this.endMarker = true,
    this.connectLength1 = 0,
    this.offsetX = 0,
    this.offsetY = 0,
    this.sourceOffsetX,
    this.sourceOffsetY,
    this.targetOffsetX,
    this.targetOffsetY,
    super.transforms,
    super.tooltip,
    super.animation,
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.expectedStyleType = StyleType.side,
    super.stateResolver,
    super.dash,
    super.expectedCoordType,
    MarkLayout? layoutTransform,
  }) : super(
         defaultShape: const EmptyShapeSpec("connector"),
         layoutTransform: layoutTransform ?? const ConnectorLayout(),
       );

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return ConnectorMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      endMarker: endMarker,
      connectLength1: connectLength1,
      offsetX: offsetX,
      offsetY: offsetY,
      sourceOffsetX: sourceOffsetX,
      sourceOffsetY: sourceOffsetY,
      targetOffsetX: targetOffsetX,
      targetOffsetY: targetOffsetY,
      transforms: rawInputTransforms,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
      dash: dash,
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => const MarkType('connector', 1);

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
    return const [MaybeIdentityYTransform(), MaybeIdentityXTransform(), MaybeSeriesTransform()];
  }
}

class ConnectorLayoutAttr extends LayoutAttr {
  Normalized? startX;
  Normalized? startY;
  Normalized? endX;
  Normalized? endY;
  bool endMarker = true;
  double connectLength1 = 0;
  double sourceOffsetX = 0;
  double sourceOffsetY = 0;
  double targetOffsetX = 0;
  double targetOffsetY = 0;

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) async {
    final sx = startX;
    final sy = startY;
    final ex = endX;
    final ey = endY;
    if (sx == null || sy == null || ex == null || ey == null) {
      return EmptyShape();
    }
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return EmptyShape();
    }

    final start = view.coord.pixelPosOf(xBinding, sx, yBinding, sy);
    final end = view.coord.pixelPosOf(xBinding, ex, yBinding, ey);
    final points = _connectorPoints(view.coord, start, end);

    if (shapeType != ShapeSpec.connector) {
      return LinkShape(
        start: points.first,
        end: points.last,
        shapeType: LinkShapeType.parse(shapeType),
        polarCenter: view.coord is PolarCoordView ? (view.coord as PolarCoordView).coordCenter : null,
        arrow: false,
        dash: dash,
      );
    }

    final shape = await chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(element: element, boundary: RectBoundary.fromRect(_boundsOf(points)), dash: dash, lineStyle: lineStyle),
    );
    return shape == null || shape is EmptyShape
        ? ConnectorShape(points: points, endMarker: endMarker, dash: dash)
        : shape;
  }

  List<Offset> _connectorPoints(CoordView coord, Offset start, Offset end) {
    if (_isTranspose(coord)) {
      final x0 = start.dx + sourceOffsetY;
      final x1 = end.dx + targetOffsetY;
      final x = x0 + connectLength1;
      final y0 = start.dy + sourceOffsetX;
      final y1 = end.dy + targetOffsetX;
      return [Offset(x0, y0), Offset(x, y0), Offset(x, y1), Offset(x1, y1)];
    }

    final y0 = start.dy - sourceOffsetY;
    final y1 = end.dy - targetOffsetY;
    final y = y0 - connectLength1;
    final x0 = start.dx - sourceOffsetX;
    final x1 = end.dx - targetOffsetX;
    return [Offset(x0, y0), Offset(x0, y), Offset(x1, y), Offset(x1, y1)];
  }

  bool _isTranspose(CoordView coord) {
    for (final action in coord.coord.transform) {
      if (action.runtimeType.toString().contains('Transpose')) {
        return true;
      }
    }
    return false;
  }

  Rect _boundsOf(List<Offset> points) {
    var left = points.first.dx;
    var right = points.first.dx;
    var top = points.first.dy;
    var bottom = points.first.dy;
    for (final point in points.skip(1)) {
      if (point.dx < left) {
        left = point.dx;
      }
      if (point.dx > right) {
        right = point.dx;
      }
      if (point.dy < top) {
        top = point.dy;
      }
      if (point.dy > bottom) {
        bottom = point.dy;
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}

class ConnectorShape extends Shape with ShapeMixin {
  @override
  Path? Function(double) prepareLerp(covariant ConnectorShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  final List<Offset> points;
  final bool endMarker;

  late final Path _path = _buildPath();
  Path? _dashPath;

  ConnectorShape({required List<Offset> points, this.endMarker = true, super.dash})
    : points = List.unmodifiable(points);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (_path.contains(point)) {
      return true;
    }
    for (var i = 0; i < points.length - 1; i++) {
      if (SegmentLine(points[i], points[i + 1]).containsPoint(point, epsilon: accuracy)) {
        return true;
      }
    }
    return false;
  }

  @override
  Path? getPath() => _path;

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (!style.canDrawStroke) {
      return;
    }
    final paint = getStrokePaint(style);
    if (dash.isEmpty) {
      canvas.drawPath(_path, paint);
      return;
    }
    final dashed = _dashPath ??= _path.dashPath(dash);
    canvas.drawPath(dashed, paint);
  }

  @override
  void onDashChanged() {
    _dashPath = null;
    super.onDashChanged();
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_path.getBounds());

  @override
  List<Curve?> onBuildSegments() {
    final curves = <Curve?>[];
    for (var i = 0; i < points.length - 1; i++) {
      curves.add(CurveUtil.ofLine(points[i], points[i + 1]));
    }
    if (endMarker && points.length >= 2) {
      final marker = _markerPoints(points[points.length - 2], points.last, 3);
      curves.add(CurveUtil.ofLine(marker[0], marker[1]));
      curves.add(CurveUtil.ofLine(marker[1], marker[2]));
      curves.add(CurveUtil.ofLine(marker[2], marker[0]));
    }
    return curves;
  }

  @override
  void rebuild() {
    _dashPath = null;
    clearCache();
    super.rebuild();
  }

  Path _buildPath() {
    final path = Path();
    if (points.isEmpty) {
      return path;
    }
    path.moveTo2(points.first);
    for (final point in points.skip(1)) {
      path.lineTo2(point);
    }
    if (endMarker && points.length >= 2) {
      final marker = _markerPoints(points[points.length - 2], points.last, 3);
      path
        ..moveTo2(marker[0])
        ..lineTo2(marker[1])
        ..lineTo2(marker[2])
        ..close();
    }
    return path;
  }

  List<Offset> _markerPoints(Offset beforeEnd, Offset end, double radius) {
    var direction = end - beforeEnd;
    if (direction.distance <= kAccuracy && points.length > 2) {
      direction = end - points[points.length - 3];
    }
    var distance = direction.distance;
    if (distance <= kAccuracy) {
      direction = const Offset(0, -1);
      distance = 1;
    }

    final unit = direction / distance;
    final normal = Offset(-unit.dy, unit.dx);
    return [end, end - unit * (2 * radius) - normal * radius, end - unit * (2 * radius) + normal * radius];
  }
}

class ConnectorLayout extends StaticMarkLayout {
  const ConnectorLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as ConnectorMark;
    final xScale = view.scaleOf(mark, Dim.x);
    final yScale = view.scaleOf(mark, Dim.y);
    if (xScale == null || yScale == null) {
      return;
    }

    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }
      final xRange = _pickRange(element.datum, xScale, isX: true);
      final yRange = _pickRange(element.datum, yScale, isX: false);
      if (xRange == null || yRange == null) {
        element.clearAttr();
        continue;
      }

      var attr = element.attr;
      if (attr is! ConnectorLayoutAttr) {
        attr = ConnectorLayoutAttr();
      }
      attr.startX = xRange.first;
      attr.endX = xRange.second;
      attr.startY = yRange.first;
      attr.endY = yRange.second;
      attr.endMarker = mark.endMarker;
      attr.connectLength1 = mark.connectLength1;
      attr.sourceOffsetX = mark.sourceOffsetX ?? mark.offsetX;
      attr.sourceOffsetY = mark.sourceOffsetY ?? mark.offsetY;
      attr.targetOffsetX = mark.targetOffsetX ?? mark.offsetX;
      attr.targetOffsetY = mark.targetOffsetY ?? mark.offsetY;
      element.attr = attr;
    }
  }

  Pair<Normalized, Normalized>? _pickRange(Datum datum, Scale scale, {required bool isX}) {
    final positions = isX ? datum.xList : datum.yList;
    final startPosition = positions.firstOrNull;
    final endPosition = positions.lastOrNull ?? startPosition;
    final start = PositionPicker.pickPosition(startPosition, scale);
    final end = PositionPicker.pickPosition(endPosition, scale);
    if (start == null || end == null) {
      return null;
    }
    return Pair(start, end);
  }
}
