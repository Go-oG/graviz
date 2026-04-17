import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

const _colors = {
  'vis': Color(0xFF4E79A7),
  'util': Color(0xFFF28E2C),
  'animate': Color(0xFFE15759),
  'query': Color(0xFF76B7B2),
  'scale': Color(0xFF59A14F),
  'data': Color(0xFFEDC949),
  'analytics': Color(0xFFBAB0AB),
  'physics': Color(0xFFB07AA1),
  'display': Color(0xFFFF9DA7),
  'flex': Color(0xFF9C755F),
};
final _wordBoundary = RegExp(r'(?=[A-Z][a-z])');

final treemapExample = ExampleItem(
  '矩形树图',
  'assets/previews/relationships/treemap/treemap_chart.png',
  sourceCode: exampleSources['relationships/treemap/treemap_chart.dart']!,
  option: ChartOption.custom(
    padding: const EdgeInsets.fromLTRB(22, 27, 33, 29),
    legend: const Legend(show: false),
    marks: [
      TreeMapMark<TreeDataMap>(
        dataProvider: _FlarePathData(),
        transformLayout: RectTreeMapLayout(
          layout: const _FlareBinaryLayout(),
          valueFun: mapTreeNodeValueGetter('size'),
          paddingInner: (_) => 1,
          round: false,
        ),
        encoders: [
          Encoder.of(
            dim: Dim.style,
            fieldName: 'package',
            accessor: (node, _) {
              final path = (node.data['name'] as String).split('.');
              final color = path.length > 1 ? _colors[path[1]] : null;
              return PaintStyle(
                fillColor: (color ?? const Color(0xFFBAB0AB)).withValues(alpha: 0.5),
                strokeColor: const Color(0xFFFFFFFF),
                strokeWidth: 1,
              );
            },
          ),
          Encoder.of(dim: Dim.label, fieldName: 'name', accessor: (node, _) => node.data['name']),
          Encoder.of(dim: Dim.of('size', isNumType: true), fieldName: 'size', accessor: (node, _) => node.data['size']),
        ],
        label: DataLabel(
          labelEmit: false,
          position: (_) => LabelPosition.bottomRight,
          offset: (element) {
            final rect = element.shape.boundary.asRect;
            return Offset(-rect.width, -rect.height - 3);
          },
          text: (element) {
            if (element is! LeafElement) return null;
            final rect = element.shape.boundary.asRect;
            if (rect.width < 4 || rect.height < 12) return null;
            final path = element.datum.rowDimData(Dim.label) as String;
            final name = path.split('.').last.split(_wordBoundary).first;
            return LabelData([
              LabelItem(
                name,
                style: LabelStyle(
                  textStyle: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 14, color: Color(0xD9000000)),
                  maxWidth: rect.width,
                  maxLines: 1,
                  overFlow: TextOverflow.clip,
                  textAlign: TextAlign.left,
                ),
              ),
            ]);
          },
        ),
        tooltip: Tooltip(item: TooltipItemSpec.field(valueDim: Dim.of('size', isNumType: true))),
      ),
    ],
    interactions: [TooltipInteraction(shared: false)],
  ),
);

class _FlareBinaryLayout extends BinaryLayout<TreeDataMap> {
  const _FlareBinaryLayout();

  @override
  void onLayout(Context context, TreeMapRuntime<TreeDataMap> layout, TreeNode<TreeDataMap> node, Rect rect) {
    // 参考图由略窄的绘图区缩放而来。在该宽高比下选择二分方向，再映射回当前视图。
    const widthScale = 0.972;
    super.onLayout(
      context,
      layout,
      node,
      Rect.fromLTRB(rect.left * widthScale, rect.top, rect.right * widthScale, rect.bottom),
    );
    for (final child in node.children) {
      final bounds = layout[child];
      bounds.left /= widthScale;
      bounds.right /= widthScale;
    }
  }
}

class _FlarePathData extends TreeDataProvider<TreeDataMap> {
  _FlarePathData() : super(idGetter: mapTreeNodeIdGetter());

  @override
  Future<Tree<TreeDataMap>> buildTree() async {
    final rows = await AssetDataProvider(asset: 'assets/data/antv/flare-treemap.json').onBuildDataTable();
    return treeFromRows(
      rows.map((row) {
        final path = row['name'] as String;
        final separator = path.lastIndexOf('.');
        return {...row, 'parentId': separator < 0 ? null : path.substring(0, separator)};
      }),
      idKey: 'name',
      builder: mapTreeDataBuilder,
    );
  }
}
