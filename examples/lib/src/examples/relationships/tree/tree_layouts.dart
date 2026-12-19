import 'dart:convert';
import 'dart:math' as math;

import '../../../model/base.dart';

import 'package:material_ui/material_ui.dart' hide Animation, Curve, Element;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'controls.dart';
import 'playground.dart';

part 'tree_layouts/drawing.dart';
part 'tree_layouts/hierarchy.dart';
part 'tree_layouts/tangled.dart';

const _assetRoot = 'assets/data/treemap/tree_layouts';

// 合并 D3 的 radial-cluster、cluster、radial-tree、tree 与 Nitaku 的 Tangled Tree 示例
final treeLayoutsExample = ExampleItem.of(
  'D3 树布局对比',
  'assets/previews/relationships/tree/tree_layouts.png',
  sourceCode: exampleSources['relationships/tree/tree_layouts.dart']!,
  builder: (_) => const _TreeLayouts(),
);

enum _LayoutMode {
  radialCluster('径向聚类树', '叶节点排列在同一个圆周上'),
  cluster('水平聚类树', '可按深度排列或将叶节点对齐到同一列'),
  radialTree('径向整齐树', '按节点深度确定半径，紧凑排列分支'),
  tree('水平整齐树', '按节点深度分层，紧凑排列分支'),
  tangled('Tangled Tree（多父节点）', '保留多个父节点，以彩色捆绑曲线连接家族');

  final String label;
  final String description;

  const _LayoutMode(this.label, this.description);

  bool get radial => this == radialCluster || this == radialTree;
  RectTreeLayout<_TreeDatum> layout(Size size, int depth) {
    const dot = Size.square(5);
    if (radial) {
      // 为最外圈标签预留空间，层间距由树的实际深度决定。
      final diameter = size.shortestSide - 300;
      return TreeRadialLayout<_TreeDatum>(
        useTidy: this == radialTree,
        rotateAngle: const Angle.radians(-math.pi / 2),
        nodeSize: dot,
        levelGap: (diameter - (depth + 1) * dot.width) / math.max(1, depth),
        splitFun: (a, b) => (a.parent == b.parent ? 1.0 : 2.0) / math.max(1, a.depth),
      );
    }
    if (this == cluster) {
      return ClusterLayout<_TreeDatum>(direction: Direction.ltr, nodeSize: dot);
    }
    return TidyTreeLayout<_TreeDatum>.uniform(
      direction: Direction.ltr,
      fitMode: TreeFitMode.stretch,
      nodeSize: dot,
    );
  }
}

typedef _Diagram = ({ChartOption option, Size size, int nodes, int links});

class _TreeLayouts extends StatefulWidget {
  const _TreeLayouts();

  @override
  State<_TreeLayouts> createState() => _TreeLayoutsState();
}

class _TreeLayoutsState extends State<_TreeLayouts> {
  late Future<List<Object?>> _data = _loadAssets();
  final _transform = TransformationController();
  _LayoutMode _mode = _LayoutMode.radialCluster;
  _Diagram? _diagram;
  Size _content = Size.zero;
  var _family = _FamilySettings();
  Size _viewport = Size.zero;

  Future<List<Object?>> _loadAssets() async => Future.wait([
    for (final name in ['flare_radial.json', 'flare.json', 'tangled.json'])
      rootBundle.loadString('$_assetRoot/$name').then(jsonDecode),
  ]);

  void _fit({bool actualSize = false}) {
    final size = _content;
    if (size.isEmpty || _viewport.isEmpty) return;
    final scale = actualSize
        ? 1.0
        : math.min(_viewport.width / size.width, _viewport.height / size.height) * 0.96;
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        math.max(0, (_viewport.width - size.width * scale) / 2),
        math.max(0, (_viewport.height - size.height * scale) / 2),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Widget _canvas(ChartOption option, Size size) => LayoutBuilder(
    builder: (context, constraints) {
      if (size != _content || constraints.biggest != _viewport) {
        _content = size;
        _viewport = constraints.biggest;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fit();
        });
      }
      return InteractiveViewer(
        transformationController: _transform,
        constrained: false,
        minScale: 0.01,
        maxScale: 8,
        boundaryMargin: EdgeInsets.all(size.longestSide),
        child: SizedBox.fromSize(
          size: size,
          child: RepaintBoundary(child: Chart(option, key: ValueKey(_mode))),
        ),
      );
    },
  );

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              const Text('布局算法'),
              DropdownButton<_LayoutMode>(
                key: const ValueKey('布局算法'),
                value: _mode,
                items: [
                  for (final mode in _LayoutMode.values)
                    DropdownMenuItem(value: mode, child: Text(mode.label)),
                ],
                onChanged: (mode) {
                  if (mode == null || mode == _mode) return;
                  setState(() {
                    _mode = mode;
                    _family = _FamilySettings();
                    _content = Size.zero;
                    _diagram = null;
                  });
                },
              ),
              IconButton(tooltip: '适应画布', onPressed: _fit, icon: const Icon(Icons.fit_screen)),
              IconButton(
                tooltip: '实际大小',
                onPressed: () => _fit(actualSize: true),
                icon: const Icon(Icons.zoom_in),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            _mode.description,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Object?>>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _data = _loadAssets()),
                    child: const Text('本地数据加载失败，点击重试'),
                  ),
                );
              }
              final data = snapshot.data;
              if (data == null) return const Center(child: CircularProgressIndicator());
              _diagram ??= _mode == _LayoutMode.tangled
                  ? _tangledDiagram(data[2] as List, _family)
                  : _hierarchyDiagram(data[_mode.radial ? 0 : 1] as Map<String, dynamic>, _mode);
              final diagram = _diagram!;
              return Column(
                children: [
                  Text(
                    '${_mode == _LayoutMode.tangled ? '希腊神话多父节点家谱' : 'Flare 层级数据'} · ${diagram.nodes} 个节点 · ${diagram.links} 条连线',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                  Expanded(
                    child: _mode == _LayoutMode.tangled
                        ? TreePanel(
                            controls: _family.controls(
                              (edit) => setState(() {
                                edit();
                                _diagram = null;
                              }),
                            ),
                            onReset: () => setState(() {
                              _family = _FamilySettings();
                              _diagram = null;
                              _content = Size.zero;
                            }),
                            child: _canvas(diagram.option, diagram.size),
                          )
                        : TreePlayground<_TreeDatum>(
                            key: ValueKey(_mode),
                            option: diagram.option,
                            size: diagram.size,
                            dense: true,
                            canvas: _canvas,
                            onReset: _fit,
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

ChartOption _chartOption(Mark mark, {EdgeInsets padding = EdgeInsets.zero}) => ChartOption(
  padding: padding,
  marks: [mark],
  coord: [CustomCoord()],
  animation: AnimationSpec.none,
  legend: Legend.none,
  toolTip: null,
  interactions: Interactions.none,
  gestureConfig: const GestureConfig(enableScroll: false, enableZoom: false),
);
