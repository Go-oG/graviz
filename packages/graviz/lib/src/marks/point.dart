import 'dart:ui';

import 'package:graviz/graviz.dart';

abstract class BasePointMark<D> extends Mark<D> {
  BasePointMark({
    required super.encoders,
    required DataProvider<D> super.dataProvider,
    super.dash,
    super.transforms,
    super.tooltip,
    super.animation = const AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.label,
    super.lineStyle,
    super.shapeBuilder,
    super.expectedStyleType = StyleType.fill,
    super.stateResolver,
    super.tileCache,
    super.defaultShape = ShapeSpec.circle,
    super.expectedCoordType = CoordType.grid,
    super.layoutTransform = const PointLayout(),
  });

  @override
  CoordType get expectedCoordType => CoordType.grid;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSizeTransform(), const MaybeSeriesTransform()];
  }
}

class PointMark<D> extends BasePointMark<D> {
  PointMark({
    required super.encoders,
    required super.dataProvider,
    super.dash,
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
    super.expectedStyleType = StyleType.fill,
    super.stateResolver,
    super.defaultShape = ShapeSpec.circle,
    super.expectedCoordType = CoordType.grid,
    super.layoutTransform,
  });

  @override
  MarkView asView(Context context) => NormalMarkView<BasePointMark>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return PointMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      dash: dash,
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
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => MarkType.point;
}

class PointLayout extends StaticMarkLayout {
  const PointLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final coord = view.coord;
    if (coord is RadarCoordView) {
      coord.syncRadarAxisScales();
    }
    for (final node in elementList) {
      if (node is LeafElement) {
        _layoutLeafElement(view, node);
        continue;
      }
      if (node is ElementGroup) {
        for (var ele in node.elementList) {
          _layoutLeafElement(view, ele);
        }
      }
    }
  }

  void _layoutLeafElement(CoreMarkView view, LeafElement node) {
    final pos = _pickPosition(view, node);
    if (pos == null) {
      node.clearAttr();
      return;
    }
    var region = node.attr;
    if (region is! Rect2LayoutAttr) {
      region = Rect2LayoutAttr(width: 0, height: 0);
      node.attr = region;
    }
    region.x = pos.dx;
    region.y = pos.dy;
    Size size = node.pickSize();
    region.width = size.width;
    region.height = size.height;
  }

  Offset? _pickPosition(CoreMarkView view, LeafElement node) {
    final coordView = view.coord;
    if (coordView is RadarCoordView) {
      final radarPosition = coordView.pickRadarPosition(node.datum);
      if (radarPosition != null) {
        return radarPosition;
      }
    }
    final xPos = PositionPicker.pick(node.datum, view.scaleOf(view.mark, Dim.x), isX: true);
    final yPos = PositionPicker.pick(node.datum, view.scaleOf(view.mark, Dim.y), isX: false);
    if (xPos == null || yPos == null) {
      return null;
    }
    return Offset(xPos, yPos);
  }
}
