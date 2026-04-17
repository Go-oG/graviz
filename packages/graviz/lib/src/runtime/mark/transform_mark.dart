import 'package:graviz/graviz.dart';

abstract class TransformMark<RD, V, E, DR extends LayoutRuntime<RD, V, E, LayoutAttr, LayoutAttr>> extends Mark<V> {
  final MarkLayout<RD, V, E, DR> transformLayout;
  final Fun2<E, PaintStyle>? edgeStyle;
  final bool drawEdge;

  TransformMark({
    required DataProvider<V> dataProvider,
    required this.transformLayout,
    this.edgeStyle,
    this.drawEdge = true,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.id,
    super.label,
    super.tooltip,
    super.expectedStyleType = StyleType.fill,
    super.lineStyle,
    List<Encoder<V>> encoders = const [],
    super.stateResolver,
    super.shapeBuilder,
    super.tileCache = false,
    super.dash,
    super.defaultShape,
  }) : super(
         dataProvider: dataProvider,
         encoders: encoders.where((e) => !e.dim.isPosDim).toList(),
         expectedCoordType: CoordType.custom,
         layoutTransform: transformLayout,
       );

  @override
  MarkType get markType => MarkType.custom;

  RD layoutData(List<V> data);

  PaintStyle? getEdgeStyle(Object? obj) {
    if (edgeStyle == null || obj is! E) {
      return null;
    }
    return edgeStyle!(obj);
  }

  @override
  PaintStyle? edgeStyleOf(Object? edge) => getEdgeStyle(edge);
}
