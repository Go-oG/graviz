import 'package:graviz/graviz.dart' hide Align;
import 'package:material_ui/material_ui.dart' hide Element, Tooltip;
import 'package:graviz_tree/graviz_tree.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final treemapDrillDownExample = ExampleItem.of(
  '矩形树图下钻',
  'assets/previews/relationships/treemap/treemap_drill_down.png',
  sourceCode: exampleSources['relationships/treemap/treemap_drill_down.dart']!,
  builder: (_) => const _ProductTreemap(),
);

class _Product {
  const _Product(this.name, {this.quantity = 0, this.children = const []});

  final String name;
  final int quantity;
  final List<_Product> children;
}

const _products = _Product(
  '商品',
  children: [
    _Product(
      '文具',
      children: [
        _Product(
          '笔',
          children: [
            _Product('铅笔', quantity: 430),
            _Product('圆珠笔', quantity: 530),
            _Product('钢笔', quantity: 80),
            _Product('水彩', quantity: 130),
          ],
        ),
        _Product('铅笔盒', quantity: 30),
        _Product('直尺', quantity: 60),
        _Product('笔记本', quantity: 160),
        _Product('其他', quantity: 80),
      ],
    ),
    _Product(
      '零食',
      children: [
        _Product('饼干', quantity: 280),
        _Product('辣条', quantity: 150),
        _Product('牛奶糖', quantity: 210),
        _Product('泡泡糖', quantity: 80),
        _Product(
          '饮品',
          children: [
            _Product('可乐', quantity: 122),
            _Product('矿泉水', quantity: 244),
            _Product('果汁', quantity: 49),
            _Product('牛奶', quantity: 82),
          ],
        ),
        _Product('其他', quantity: 40),
      ],
    ),
    _Product('其他', quantity: 450),
  ],
);
const _palette = [
  Color(0xFF3689FF),
  Color(0xFF45CCCC),
  Color(0xFFF08E56),
  Color(0xFFB17ED2),
  Color(0xFF5DAE61),
  Color(0xFFE5BC43),
];

class _ProductTreemap extends StatefulWidget {
  const _ProductTreemap();

  @override
  State<_ProductTreemap> createState() => _ProductTreemapState();
}

class _ProductTreemapState extends State<_ProductTreemap> {
  final _drill = TreeDrillController<_Product>();
  late final _provider = ConstTreeDataProvider(
    _buildTree(),
    idGetter: (node) =>
        [...node.ancestors.map((parent) => parent.data.name).toList().reversed, node.data.name].join('/'),
  );
  static const _labelStyle = LabelStyle(
    textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 14, color: Color(0xFF242424)),
    maxLines: 1,
    overFlow: TextOverflow.clip,
    textAlign: TextAlign.left,
  );

  static final _outlineStyle = _labelStyle.copyWith(
    textStyle: TextStyle(
      fontFamily: 'NotoSansSC',
      fontSize: 14,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFFFFF),
    ),
  );

  late final _chart = ChartOption.custom(
    marks: [
      TreeMapMark<_Product>(
        dataProvider: _provider,
        drillController: _drill,
        maxVisibleDepth: 1,
        transformLayout: RectTreeMapLayout(
          layout: const BinaryLayout(),
          valueFun: (node) => node.data.quantity.toDouble(),
          paddingInner: (_) => 1,
        ),
        encoders: [
          Encoder.of(
            dim: Dim.style,
            fieldName: '商品分类',
            accessor: (node, _) {
              final index = node.parent?.children.indexOf(node) ?? 0;
              return PaintStyle.fill(fillColor: _palette[index % _palette.length]);
            },
          ),
        ],
        label: DataLabel(
          labelEmit: false,
          position: (_) => LabelPosition.bottomRight,
          offset: (element) {
            final rect = element.shape.boundary.asRect;
            return Offset(5 - rect.width, 3 - rect.height);
          },
          text: (element) {
            if (element is! LeafElement) return null;
            final rect = element.shape.boundary.asRect;
            if (rect.width <= 10 || rect.height < 20) return null;
            final name = (element.datum.origin as TreeNode<_Product>).data.name;
            final style = _labelStyle.copyWith(maxWidth: rect.width - 10);
            return LabelData([
              LabelItem(name, style: _outlineStyle.copyWith(maxWidth: rect.width - 10)),
              LabelItem(name, style: style),
            ]);
          },
        ),
        tooltip: Tooltip(
          item: TooltipItemSpec.mapper((context, view, element, tooltip) {
            final leaf = element as LeafElement;
            final product = (leaf.datum.origin as TreeNode<_Product>).data;
            final quantity = (leaf.attr as RectLayoutAttr).value.toInt();
            return TooltipItem(
              title: product.name,
              desc: '数量 $quantity',
              value: quantity,
              element: leaf,
              markIndex: leaf.datum.markIndex,
              shape: leaf.generateShapeType(),
              style: leaf.style,
              titleStyle: tooltip.getTitleStyle(context),
              descStyle: tooltip.getItemDescStyle(context),
            );
          }),
        ),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [
      DrillDownInteraction<_Product>(
        leafBehavior: TreeLeafDrillBehavior.ignore,
        events: const [TriggerEvent.tap, TriggerEvent.keyDown],
      ),
      TooltipInteraction(shared: false),
    ],
  );

  Tree<_Product> _buildTree() {
    final tree = Tree<_Product>();
    void add(_Product product, [_Product? parent]) {
      tree.add(parent, product);
      for (final child in product.children) {
        add(child, product);
      }
    }

    add(_products);
    return tree;
  }

  @override
  void dispose() {
    _drill.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(34, 18, 40, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListenableBuilder(
            listenable: _drill,
            builder: (context, _) {
              final path = _drill.breadcrumb;
              return Align(
                alignment: Alignment.centerLeft,
                child: DefaultTextStyle(
                  style: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF242B34)),
                  child: Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!_drill.hasDrilled)
                        for (final (index, category) in _products.children.indexed)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ColoredBox(color: _palette[index], child: const SizedBox.square(dimension: 8)),
                              const SizedBox(width: 8),
                              Text(category.name),
                            ],
                          )
                      else
                        for (final (index, node) in path.indexed) ...[
                          if (index > 0) const Text('›'),
                          if (index == path.length - 1)
                            Text(node.data.name, style: const TextStyle(color: Color(0xFF873BF4)))
                          else
                            InkWell(onTap: () => _drill.drillToAncestor(node), child: Text(node.data.name)),
                        ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(child: Chart(_chart)),
      ],
    ),
  );
}
