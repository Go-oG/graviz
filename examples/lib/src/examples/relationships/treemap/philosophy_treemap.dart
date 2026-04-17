import 'package:examples/src/data/asset_tree_data_provider.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final treemapExample = ExampleItem(
  '矩形树图 · 哲学学派',
  'assets/previews/relationships/treemap/philosophy_treemap.jpg',
  sourceCode: exampleSources['relationships/treemap/philosophy_treemap.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
    legend: const Legend(
      type: LegendType.discrete,
      icon: ShapeSpec.circle,
      maxWidth: null,
      layout: LegendLayout.paged,
      pageSize: 10,
      hGap: 0,
      vGap: 0,
      margin: EdgeInsets.only(bottom: 12),
      pager: _VerticalLegendPager(),
    ),
    marks: [
      TreeMapMark<TreeDataMap>(
        dataProvider: AssetTreeDataProvider(
          'assets/data/alipay/5155ef81-db23-49f3-b72b-d436a219d289.json',
        ),
        transformLayout: RectTreeMapLayout(
          layout: const SquareLayout(),
          valueFun: (node) => node.isLeaf ? 1 : 0,
        ),
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(
            dim: Dim.style,
            fieldName: '学派',
            accessor: (node, _) => _schoolOf(node),
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _schoolColors.keys.toList(),
              ranges: [
                for (final color in _schoolColors.values)
                  PaintStyle(
                    fillColor: color,
                    strokeColor: Color.lerp(color, const Color(0xFF000000), 0.045),
                    strokeWidth: 0.6,
                  ),
              ],
            ),
          ),
          Encoder.of(dim: Dim.label, fieldName: '哲学家', accessor: (node, _) => node.data['name']),
        ],
        label: DataLabel(
          position: (_) => LabelPosition.bottomRight,
          text: (element) {
            if (element is! LeafElement) return null;
            final bounds = element.shape.boundary.asRect;
            if (bounds.width < 26 || bounds.height < 26) return null;
            final name = element.datum.rowDimData(Dim.label) as String;
            return LabelData([
              LabelItem(
                name.length > 5 ? '${name.substring(0, 4)}...' : name,
                // 利用右下锚点的左上对齐方式，把文字平移到色块内部
                offset: Offset(8 - bounds.width, 4 - bounds.height),
                style: _nameStyle.copyWith(maxWidth: bounds.width - 16),
              ),
            ]);
          },
        ),
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.label, valueDim: Dim.label),
        ),
      ),
    ],
    interactions: [
      ElementHighlight(),
      LegendHighlight(trigger: LegendHighlightTrigger.both),
      TooltipInteraction(shared: false),
    ],
  ),
);

const _schoolColors = {
  '自然学派': Color(0xFF6195FA),
  '理性主义': Color(0xFFCFDEFD),
  '雅典的哲学': Color(0xFF66DAAD),
  '希腊哲学': Color(0xFFCFF4E3),
  '基督教': Color(0xFF667698),
  '中世纪': Color(0xFFD2D6E2),
  '文艺复兴': Color(0xFFF4C02E),
  '巴洛克时期': Color(0xFFFCEBBD),
  '经验主义': Color(0xFF7466F9),
  '浪漫主义': Color(0xFFD6D0FC),
  '个人主义': Color(0xFF74CDEF),
  '共产主义': Color(0xFFD4EFF8),
  '自然主义': Color(0xFF9967BE),
  '存在主义': Color(0xFFE1D1EC),
};

const _nameStyle = LabelStyle(
  textStyle: TextStyle(
    color: Color(0xFF161616),
    fontFamily: 'NotoSansSC',
    fontSize: 17,
    fontWeight: FontWeight.w500,
  ),
  maxLines: 1,
  textAlign: TextAlign.left,
  ellipsis: '…',
);

String _schoolOf(TreeNode<TreeDataMap> node) {
  if (node.isRoot) return node.children.first.data['name'] as String;
  final school = node.parent!.isRoot ? node : node.parent!;
  return school.data['name'] as String;
}

class _VerticalLegendPager implements LegendPager {
  const _VerticalLegendPager();

  @override
  Widget build(BuildContext context, LegendPagerContext details) {
    final labels = Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(
          Icons.arrow_drop_up,
          labels?.previousPageTooltip,
          details.canPrevious ? details.previous : null,
        ),
        Text('${details.pageIndex + 1}/${details.pageCount}', style: _nameStyle.textStyle),
        _button(
          Icons.arrow_drop_down,
          labels?.nextPageTooltip,
          details.canNext ? details.next : null,
        ),
      ],
    );
  }

  Widget _button(IconData icon, String? tooltip, VoidCallback? onPressed) => IconButton(
    icon: Icon(icon, size: 32),
    tooltip: tooltip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 32, height: 18),
    style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
  );
}
