import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/flare2.dart';
import '../../../data/model.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectTreeMapExample = ExampleItem.of(
  '矩形树图布局',
  'assets/previews/relationships/treemap/rect.png',
  sourceCode: exampleSources['relationships/treemap/rect.dart']!,
  builder: (_) => const _RectTreeMaps(),
);

const _levelStyles = [
  PaintStyle(fillColor: Color(0xFFEAF1FF), strokeColor: Color(0xFF45699B), strokeWidth: 1.8),
  PaintStyle(fillColor: Color(0xFFE8F7F1), strokeColor: Color(0xFF3E8B6D), strokeWidth: 1.4),
  PaintStyle(fillColor: Color(0xFFFFF4D7), strokeColor: Color(0xFFB98218), strokeWidth: 1.2),
  PaintStyle(fillColor: Color(0xFFFFE8E2), strokeColor: Color(0xFFC45F43), strokeWidth: 1),
  PaintStyle(fillColor: Color(0xFFF0E9FF), strokeColor: Color(0xFF7752B8), strokeWidth: 0.8),
];

enum _LayoutMode {
  binary('二分'),
  dice('横向'),
  slice('纵向'),
  sliceDice('交替切片'),
  square('方形'),
  resquare('重排方形');

  final String label;

  const _LayoutMode(this.label);

  RectTreeMapLayout<TreeItem> createLayout() => RectTreeMapLayout(
    layout: switch (this) {
      binary => const BinaryLayout<TreeItem>(),
      dice => const DiceLayout<TreeItem>(),
      slice => const SliceLayout<TreeItem>(),
      sliceDice => const SliceDiceLayout<TreeItem>(),
      square => const SquareLayout<TreeItem>(),
      resquare => const ResquareLayout<TreeItem>(),
    },
    valueFun: (node) => node.data.value ?? 0,
  );
}

class _RectLayout extends TreeMapLayout<TreeItem, RectLayoutAttr> {
  RectTreeMapLayout<TreeItem> algorithm = _LayoutMode.binary.createLayout();

  @override
  RectLayoutAttr generateNodeAttr(TreeNode<TreeItem> node) => algorithm.generateNodeAttr(node);

  @override
  void onLayout(CoreMarkView view, TreeMapRuntime<TreeItem> runtime, LayoutCallback callback) =>
      algorithm.onLayout(view, runtime, callback);

  // 本页始终展示整棵树，使用完整布局流程保留节点间的过渡动画
  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;
}

class _RectTreeMaps extends StatefulWidget {
  const _RectTreeMaps();

  @override
  State<_RectTreeMaps> createState() => _RectTreeMapsState();
}

class _RectTreeMapsState extends State<_RectTreeMaps> {
  final _controller = ChartController();
  final _layout = _RectLayout();
  final _provider = ConstTreeDataProvider(
    treeFromMap<TreeItem>(
      flare2Data,
      builder: (name, value, parent) => TreeItem(parent == null ? name : '${parent.id}/$name', name, value: value),
    ),
    idGetter: (node) => node.data.id,
  );
  _LayoutMode _mode = _LayoutMode.binary;
  late final _option = ChartOption.custom(
    marks: [
      TreeMapMark<TreeItem>(
        id: 'rect-treemap',
        transformLayout: _layout,
        dataProvider: _provider,
        onlyDrawLeaf: false,
        encoders: [TreeMapMark.depthStyleEncoder<TreeItem>((node, depth) => _levelStyles[depth % _levelStyles.length])],
        animation: const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(
            animation: MorphAnimation(),
            duration: Duration(milliseconds: 650),
            curve: Curves.easeInOutCubic,
            threshold: 0,
          ),
        ),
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
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('布局算法', style: TextStyle(fontSize: 14, color: Color(0xFF242424))),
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
                  _option.requestLayout('rect-treemap');
                },
              ),
          ],
        ),
      ),
      Expanded(child: Chart(_option, controller: _controller)),
    ],
  );
}
