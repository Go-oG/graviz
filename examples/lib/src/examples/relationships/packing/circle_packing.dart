import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../../data/asset_tree_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

const _depthColors = [Color(0xFFA8F5D1), Color(0xFF77D9CC), Color(0xFF53B9C5), Color(0xFF4397B9), Color(0xFF4277A3)];

final circlePackingExample = ExampleItem(
  '打包图',
  'assets/previews/relationships/packing/circle_packing.jpg',
  sourceCode: exampleSources['relationships/packing/circle_packing.dart']!,
  option: ChartOption.custom(
    padding: const EdgeInsets.fromLTRB(58, 57, 0, 25),
    legend: Legend.none,
    marks: [
      TreeMapMark<TreeDataMap>(
        dataProvider: _FlarePackData(),
        onlyDrawLeaf: false,
        transformLayout: _CirclePackingLayout(),
        encoders: [
          TreeMapMark.depthStyleEncoder<TreeDataMap>((node, depth) {
            final color = _depthColors[depth.clamp(0, _depthColors.length - 1)];
            return PaintStyle.fill(fillColor: color);
          }),
        ],
        label: DataLabel(
          labelEmit: false,
          position: (_) => LabelPosition.center,
          text: (element) {
            if (element is! LeafElement) return null;
            final node = element.datum.origin as TreeNode<TreeDataMap>;
            final circle = element.attr as PackLayoutAttr;
            if (!node.isLeaf || circle.r < 15.3) return null;
            return LabelData([
              LabelItem(
                node.data['name'] as String,
                style: LabelStyle(
                  textStyle: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 16, color: Color(0xFFF4FFFF)),
                  maxWidth: circle.r * 2 - 3,
                  maxLines: 1,
                  textAlign: TextAlign.left,
                  overFlow: TextOverflow.clip,
                ),
              ),
            ]);
          },
        ),
      ),
    ],
    interactions: Interactions.none,
  ),
);

class _CirclePackingLayout extends PackLayout<TreeDataMap> {
  _CirclePackingLayout()
    : super(_valueOf, paddingFun: (_) => 7, sortFun: (a, b) => (b['total'] as double).compareTo(a['total'] as double));

  @override
  void onLayout(CoreMarkView view, PackRuntime<TreeDataMap> runtime, LayoutCallback callback) {
    super.onLayout(view, runtime, callback);
    // 参考图的纵坐标自下向上，翻转圆心即可保留打包算法的半径和间距
    runtime.data.root?.visitBefore((node) {
      final circle = runtime[node];
      circle.y = view.height - circle.y;
      return VisitResult.continueVisit;
    });
  }
}

double _valueOf(TreeDataMap row) => (row['value'] as num?)?.toDouble() ?? 0;

class _FlarePackData extends AssetTreeDataProvider {
  _FlarePackData()
    : super(
        'assets/data/antv/flare.json',
        idGetter: (node) => [...node.ancestors.map((parent) => parent.data['name']), node.data['name']].join('/'),
      );

  @override
  Future<Tree<TreeDataMap>> buildTree() async {
    final tree = await super.buildTree();
    tree.root!.visitAfter((node) {
      // 按整个子树的权重排序，叶子圆的面积仍只取自身的值
      node.data['total'] = node.children.fold<double>(
        _valueOf(node.data),
        (sum, child) => sum + (child.data['total'] as double),
      );
      return VisitResult.continueVisit;
    });
    return tree;
  }
}
