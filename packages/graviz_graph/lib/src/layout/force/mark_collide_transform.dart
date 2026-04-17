import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///通过力模拟消除 Mark 元素之间的碰撞
final class ForceCollideMarkTransform extends MarkTransform {
  final AxisDim mainAxis;
  final int iterations;
  final int collisionIterations;
  final double padding;
  final double collisionStrength;
  final double mainAxisStrength;
  final double crossAxisStrength;

  const ForceCollideMarkTransform({
    this.mainAxis = AxisDim.y,
    this.iterations = 200,
    this.collisionIterations = 2,
    this.padding = 1,
    this.collisionStrength = 1,
    this.mainAxisStrength = 1,
    this.crossAxisStrength = 0,
  }) : assert(iterations >= 0),
       assert(collisionIterations > 0),
       assert(padding >= 0),
       assert(collisionStrength >= 0 && collisionStrength <= 1),
       assert(mainAxisStrength >= 0),
       assert(crossAxisStrength >= 0);

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  bool get postLayoutEnabled => true;

  @override
  List<Object?> get props => [
    mainAxis,
    iterations,
    collisionIterations,
    padding,
    collisionStrength,
    mainAxisStrength,
    crossAxisStrength,
  ];

  @override
  void onPostLayout(
    MarkView view,
    LayoutReason reason,
    List<MarkLayoutItem> items,
  ) {
    if (items.length < 2 || iterations == 0) {
      return;
    }

    final vertices = <Vertex<MarkLayoutItem>>[
      for (var i = 0; i < items.length; i++)
        Vertex(id: 'mark-layout:$i', data: items[i]),
    ];
    final graph = Graph<MarkLayoutItem, Never>(vertices: vertices);
    final attrs = <Vertex<MarkLayoutItem>, GForceVertexAttr>{};
    for (final vertex in vertices) {
      final boundary = vertex.data!.boundary;
      attrs[vertex] = GForceVertexAttr(vertex.id, boundary.size)
        ..x = boundary.boxCenter.dx
        ..y = boundary.boxCenter.dy;
    }

    final runtime = _MarkForceRuntime(
      context: view.context,
      mark: view.mark,
      data: graph,
      attrs: attrs,
    );
    final forceGraph = ForceGraph<MarkLayoutItem, Never>(graph, runtime);
    final simulation = GForceSimulation<MarkLayoutItem, Never>(
      view.context,
      () {},
      forceGraph,
    )..viewSize = Size(view.width, view.height);

    final visualMainAxis = view.coord.visualAxisOf(mainAxis);
    final xStrength = visualMainAxis == AxisDim.x
        ? mainAxisStrength
        : crossAxisStrength;
    final yStrength = visualMainAxis == AxisDim.y
        ? mainAxisStrength
        : crossAxisStrength;
    simulation
      ..optPerformance = true
      ..addForce(
        CollideForce<MarkLayoutItem, Never>(
          radiusFun: (vertex, _, _) =>
              vertex.data!.boundary.size.longestSide / 2 + padding,
          iterations: collisionIterations,
          strength: collisionStrength,
        ),
      );
    if (xStrength > 0) {
      simulation.addForce(
        XForce<MarkLayoutItem, Never>(
          xFun: (vertex, _, _) => vertex.data!.position.dx,
          strengthFun: (_, _, _) => xStrength,
        ),
      );
    }
    if (yStrength > 0) {
      simulation.addForce(
        YForce<MarkLayoutItem, Never>(
          yFun: (vertex, _, _) => vertex.data!.position.dy,
          strengthFun: (_, _, _) => yStrength,
        ),
      );
    }

    try {
      // 逐帧迭代并在稳定态提前收敛，避免在已分离后空转剩余轮次
      for (var i = 0; i < iterations; ++i) {
        simulation.tick(iterations: 1, byUser: false);
        if (simulation.shouldStopAfterTick()) break;
      }
      final attrList = forceGraph.vertexAttrs;
      for (var i = 0; i < vertices.length; ++i) {
        final attr = attrList[i];
        vertices[i].data!.position = Offset(attr.x, attr.y);
      }
    } finally {
      simulation.dispose();
    }
  }
}

final class _MarkForceRuntime
    extends
        GraphLayoutRuntime<
          MarkLayoutItem,
          Never,
          GForceVertexAttr,
          GForceEdgeAttr<Never>
        > {
  final Map<Vertex<MarkLayoutItem>, GForceVertexAttr> attrs;

  _MarkForceRuntime({
    required super.context,
    required super.mark,
    required super.data,
    required this.attrs,
  }) : super(
         vertexBuilder: (_, _) => throw UnsupportedError(
           'Mark force runtime does not build vertex attrs',
         ),
         edgeBuilder: GForceEdgeAttr.new,
         vertexNodeMap: const {},
         edgeMap: const {},
       );

  @override
  GForceVertexAttr operator [](Vertex<MarkLayoutItem> vertex) => attrs[vertex]!;

  @override
  void operator []=(Vertex<MarkLayoutItem> vertex, GForceVertexAttr attr) =>
      attrs[vertex] = attr;

  @override
  LeafElement? element(Vertex<MarkLayoutItem> value) => null;

  @override
  Iterable<LeafElement> get vertexElementList => const [];
}
