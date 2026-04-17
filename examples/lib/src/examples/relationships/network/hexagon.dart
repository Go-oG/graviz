import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'common.dart';

final hexagonExample = ExampleItem.of(
  '六边形布局',
  'assets/previews/relationships/network/hexagon.png',
  sourceCode: exampleSources['relationships/network/hexagon.dart']!,
  builder: (_) => const _HexagonLayouts(),
);

enum _LayoutMode {
  rect('矩形'),
  ring('环形'),
  parallel('平行四边形'),
  triangle('三角形');

  final String label;

  const _LayoutMode(this.label);

  HexBinLayout<String> createLayout() => switch (this) {
    rect => HexRectLayout<String>(radius: 28),
    ring => HexagonsLayout<String>(radius: 28),
    parallel => HexParallelLayout<String>(radius: 28),
    triangle => HexTriangleLayout<String>(radius: 28),
  };
}

class _HexagonLayout extends HexBinLayout<String> {
  HexBinLayout<String> algorithm = _LayoutMode.rect.createLayout();

  _HexagonLayout() : super(radius: 28);

  @override
  Map<Vertex<String>, Hex> onLayoutPosition(HexbinRuntime<String> runtime, AnimationType type, HexbinParams params) =>
      algorithm.onLayoutPosition(runtime, type, params);

  @override
  Offset zeroPosition(HexbinParams params) => algorithm.zeroPosition(params);
}

class _HexagonLayouts extends StatefulWidget {
  const _HexagonLayouts();

  @override
  State<_HexagonLayouts> createState() => _HexagonLayoutsState();
}

class _HexagonLayoutsState extends State<_HexagonLayouts> {
  final _controller = ChartController();
  final _layout = _HexagonLayout();
  final _provider = ConstGraphDataProvider(buildAlphabetGraph());
  _LayoutMode _mode = _LayoutMode.rect;
  late final _option = _buildOption();

  ChartOption _buildOption() => ChartOption.custom(
    marks: [
      GraphMark<String, String>(
        id: 'hexagon',
        layout: _layout,
        dataProvider: _provider,
        animation: const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(
            animation: MorphAnimation(),
            duration: Duration(milliseconds: 650),
            curve: Curves.easeInOutCubic,
          ),
        ),
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (vertex, _) => vertex.id),
          Encoder.of(dim: Dim.style, accessor: (vertex, _) => vertex.id),
        ],
      ),
    ],
    legend: const Legend(show: false),
  );

  @override
  void dispose() {
    _controller.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('布局算法'),
            for (final mode in _LayoutMode.values)
              ChoiceChip(
                label: Text(mode.label),
                selected: mode == _mode,
                showCheckmark: false,
                onSelected: (selected) {
                  if (!selected || mode == _mode) return;
                  setState(() {
                    _mode = mode;
                    _layout.algorithm = mode.createLayout();
                  });
                  _option.requestLayout('hexagon');
                },
              ),
          ],
        ),
      ),
      Expanded(child: Chart(_option, controller: _controller)),
    ],
  );
}
