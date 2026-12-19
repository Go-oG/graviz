import 'package:graviz/graviz.dart';

import '../graviz_graph.dart';

class GraphMark<V, E>
    extends
        TransformMark<
          Graph<V, E>,
          Vertex<V>,
          Edge<E>,
          GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr>
        > {
  GraphMark({
    required GraphLayout<V, E, LayoutAttr, LayoutAttr> layout,
    required GraphDataProvider<V, E> dataProvider,
    super.edgeStyle,
    super.drawEdge,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.id,
    super.label,
    super.tooltip,
    super.encoders,
    super.expectedStyleType,
    super.lineStyle,
    super.shapeBuilder,
    super.coordId,
    super.stateResolver,
    super.dash,
    super.defaultShape = ShapeSpec.circle,
    super.tileCache,
  }) : super(dataProvider: dataProvider, transformLayout: layout);

  @override
  Graph<V, E> layoutData(List<Vertex<V>> data) =>
      (dataProvider as GraphDataProvider<V, E>).graph;

  @override
  MarkView asView(Context context) => GraphView<V, E>(context, this);

  @override
  Mark<Vertex<V>> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<Vertex<V>>> encoders,
    required DataProvider<Vertex<V>> dataProvider,
  }) {
    return GraphMark<V, E>(
      layout: transformLayout as GraphLayout<V, E, LayoutAttr, LayoutAttr>,
      dataProvider: dataProvider as GraphDataProvider<V, E>,
      id: id,
      coordId: coordId,
      encoders: encoders,
      animation: animation,
      tooltip: tooltip,
      transforms: transforms,
      edgeStyle: edgeStyle,
      drawEdge: drawEdge,
      backgroundColor: backgroundColor,
      clip: clip,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      dash: dash,
      defaultShape: defaultShape,
    );
  }
}
