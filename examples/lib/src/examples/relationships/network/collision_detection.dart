import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';

// 迁移自 https://observablehq.com/@d3/collision-detection/2
final collisionDetectionExample = ExampleItem.of(
  '碰撞检测',
  'assets/previews/relationships/network/collision_detection.png',
  sourceCode: exampleSources['relationships/network/collision_detection.dart']!,
  builder: (_) => const _CollisionDetection(),
);

class _CollisionCircle {
  final double radius;
  final int group;

  const _CollisionCircle(this.radius, this.group);
}

class _CollisionDetection extends StatelessWidget {
  const _CollisionDetection();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: _CollisionCanvas(key: ValueKey(side), side: side),
          ),
        );
      },
    );
  }
}

class _CollisionCanvas extends StatefulWidget {
  final double side;

  const _CollisionCanvas({super.key, required this.side});

  @override
  State<_CollisionCanvas> createState() => _CollisionCanvasState();
}

class _CollisionCanvasState extends State<_CollisionCanvas> {
  late final ConstGraphDataProvider<_CollisionCircle, Never> _provider;
  late final GraphForceLayout<_CollisionCircle, Never> _layout;
  late final ChartOption _option;

  @override
  void initState() {
    super.initState();
    final random = DefaultLCG();
    final k = widget.side / 200;
    final graph = Graph<_CollisionCircle, Never>(
      vertices: [
        for (var index = 0; index < 200; index++)
          Vertex(id: '$index', data: _CollisionCircle(k * (1 + 3 * random.lcg()), index == 0 ? 0 : index % 4 + 1)),
      ],
    );
    _provider = ConstGraphDataProvider(graph);
    _layout = GraphForceLayout<_CollisionCircle, Never>(
      [
        XForce(xFun: (_, _, _) => 0, strengthFun: (_, _, _) => 0.01),
        YForce(yFun: (_, _, _) => 0, strengthFun: (_, _, _) => 0.01),
        CollideForce(radiusFun: (vertex, _, _) => (vertex.data as _CollisionCircle).radius + 1, iterations: 3),
        ManyBodyForce(strengthFun: (node, _, size) => node.id == '0' ? -size.width * 2 / 3 : 0),
      ],
      alphaTarget: 0.3,
      velocityDecay: 0.1,
      // 原例持续运行，每帧只推进一次模拟，退出页面时停止
      maxIterations: 1 << 30,
      maxFrameBudget: Duration.zero,
      fpsRatio: 0,
      nodeSizeFun: (vertex) => Size.square(vertex.data!.radius * 2),
    );
    _option = ChartOption(
      marks: [
        GraphMark<_CollisionCircle, Never>(
          layout: _layout,
          dataProvider: _provider,
          animation: AnimationSpec.none,
          encoders: [
            Encoder.of(
              dim: Dim.style,
              accessor: (vertex, _) {
                final circle = vertex.data!;
                return circle.group == 0
                    ? PaintStyle.empty
                    : PaintStyle.fill(fillColor: Palette.schemeTableau10[(circle.group + 2) % 4]);
              },
            ),
          ],
        ),
      ],
      legend: const Legend(show: false),
      toolTip: null,
      interactions: [GNodeFollowPointerInteraction(nodeId: '0', pinOnEnd: true)],
    );
  }

  @override
  void dispose() {
    for (final interaction in _option.interactions) {
      interaction.dispose();
    }
    _layout.stopLayout();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Chart(_option);
}
