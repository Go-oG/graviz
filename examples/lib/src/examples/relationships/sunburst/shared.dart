import 'package:examples/src/data/asset_tree_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef SunburstNode = TreeNode<TreeDataMap>;
typedef SunburstStyle = PaintStyle Function(SunburstNode node, int index);

const _white = Color(0xFFFFFFFF);
const _labels = {'类别 3.1', '类别 3.1.1', '类别 3.1.2', '类别 3.1.2.1', '类别 3.2', '类别 3.5', '类别 2.1', '类别 2.1.1', '类别 2.5', '类别 2.5.1'};
const _labelStyle = LabelStyle(
  textStyle: TextStyle(color: _white, fontFamily: 'NotoSansSC', fontSize: 12),
);

ChartOption sunburstChart({
  bool coffee = false,
  bool labels = false,
  SunburstStyle? style,
  Tooltip? tooltip,
  List<Interaction> interactions = const [],
  StateResolver? stateResolver,
}) {
  final data = _SunburstDataProvider(coffee: coffee);
  return ChartOption(
    marks: [
      TreeMapMark<TreeDataMap>(
        dataProvider: data,
        transformLayout: SunburstTransform(valueFun: data.leafValue, radius: [coffee ? Num.zero : Num.percent(0.2), Num.percent(0.9)]),
        encoders: [
          Encoder.of(
            dim: Dim.style,
            accessor: (node, _) => node.isRoot ? const PaintStyle.fill(fillColor: Color(0x00000000)) : (style ?? _branchStyle)(node, data.indexOf(node)),
          ),
        ],
        label: labels ? _sunburstLabels() : null,
        stateResolver: stateResolver ?? StateResolvers.defaultResolver,
      ),
    ],
    toolTip: tooltip,
    interactions: interactions,
  );
}

DataLabel _sunburstLabels() => DataLabel(
  position: (_) => LabelPosition.inside,
  offset: (element) {
    final node = element is LeafElement ? element.datum.origin : null;
    return Offset(node is SunburstNode && node.data['label'] == '类别 3.1.1' ? 4 : 0, -1);
  },
  style: (_) => _labelStyle,
  transform: HideOverlapTransform(),
  text: (element) {
    final node = element is LeafElement ? element.datum.origin : null;
    if (node is! SunburstNode) return null;
    final label = node.data['label'];
    return label is String && _labels.contains(label) ? LabelData([LabelItem(label)]) : null;
  },
);

PaintStyle sunburstFill(Color color) => PaintStyle(fillColor: color, strokeColor: _white, strokeWidth: 0.55);

const _branchColors = [
  [Color(0xFF4295FF), Color(0xFF59A6FF), Color(0xFF6FB2FF), Color(0xFF84BEFF), Color(0xFF96C8FF), Color(0xFFA5D0FF)],
  [Color(0xFF4DD1D1), Color(0xFF61D8D8), Color(0xFF75DDDD), Color(0xFF88E3E3), Color(0xFF99E7E8), Color(0xFFA8ECEC)],
  [Color(0xFFF29A68), Color(0xFFF4A980), Color(0xFFF5B693), Color(0xFFF7C1A4), Color(0xFFF7CAB1), Color(0xFFF9D1BD)],
];

PaintStyle _branchStyle(SunburstNode node, int _) => sunburstFill(branchColor(node));

Color branchColor(SunburstNode node) {
  var branch = node;
  while (branch.parent != null && !branch.parent!.isRoot) {
    branch = branch.parent!;
  }
  final name = branch.data['label'] ?? branch.data['name'];
  final ramp = switch (name) {
    '类别 3' || '中南美洲' => _branchColors[0],
    '类别 2' || '亚洲' => _branchColors[1],
    _ => _branchColors[2],
  };
  return ramp[(node.depth - 1).clamp(0, ramp.length - 1)];
}

const _depthOpacity = [1.0, 0.88, 0.76, 0.65, 0.56, 0.48];

Color fadeWithDepth(Color color, int depth, {int fromDepth = 1}) {
  final opacity = _depthOpacity[(depth - 1).clamp(0, _depthOpacity.length - 1)];
  return Color.lerp(_white, color, (opacity / _depthOpacity[fromDepth - 1]).clamp(0.0, 1.0))!;
}

class _SunburstDataProvider extends AssetTreeDataProvider {
  _SunburstDataProvider({required bool coffee})
    : weightKey = coffee ? 'value' : 'sum',
      super(coffee ? 'assets/data/alipay/coffee.json' : 'assets/data/alipay/sunburst.json', idKey: coffee ? 'name' : 'label');

  final String weightKey;
  final _weights = <SunburstNode, double>{};
  final _indexes = <SunburstNode, int>{};

  double leafValue(SunburstNode node) => node.isLeaf ? mapTreeNodeValue(node, weightKey) : 0;

  int indexOf(SunburstNode node) => _indexes[node]!;

  int compare(SunburstNode a, SunburstNode b) {
    final byWeight = _weights[b]!.compareTo(_weights[a]!);
    if (byWeight != 0) return byWeight;
    final siblings = a.parent!.children;
    return siblings.indexOf(a).compareTo(siblings.indexOf(b));
  }

  @override
  Future<Tree<TreeDataMap>> buildTree() async {
    final tree = await super.buildTree();
    final root = tree.root;
    _weights.clear();
    _indexes.clear();
    if (root == null) return tree;

    // 按叶节点汇总权重，避免把父节点已有的汇总值再计一次
    root.visitAfter((node) {
      _weights[node] = node.isLeaf ? leafValue(node) : node.children.fold<double>(0, (sum, child) => sum + _weights[child]!);
      return VisitResult.continueVisit;
    });

    // 按绘制顺序逐层分配颜色索引，权重相同时沿用数据中的顺序
    final nodes = [root];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      _indexes[node] = i - 1;
      nodes.addAll(node.children.toList()..sort(compare));
    }
    return tree;
  }
}
