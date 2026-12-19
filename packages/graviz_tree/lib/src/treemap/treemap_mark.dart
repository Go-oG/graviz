import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef TreeMapDepthStyleBuilder<D> =
    PaintStyle Function(TreeNode<D> node, int depth);

///树形视图相关的
class TreeMapMark<D> extends BaseTreeMark<D> {
  TreeMapMark({
    required TreeMapLayout<D, LayoutAttr> transformLayout,
    required super.dataProvider,
    super.style,
    super.drawEdge = false,
    super.edgeStyle,
    super.transforms,
    super.onlyDrawLeaf = true,
    super.maxVisibleDepth,
    super.tooltip,
    super.animation,
    super.backgroundColor,
    super.id,
    super.clip,
    super.encoders,
    super.label,
    super.drillController,
    super.expansionController,
    super.shapeBuilder,
    super.stateResolver,
    super.coordId,
    super.expectedStyleType,
    super.lineStyle,
    super.dash,
    super.defaultShape = ShapeSpec.rect,
    super.tileCache,
  }) : assert(maxVisibleDepth == null || maxVisibleDepth >= 0),
       super(layout: transformLayout);

  @override
  TreeMapLayout<D, LayoutAttr> get transformLayout {
    return super.transformLayout as TreeMapLayout<D, LayoutAttr>;
  }

  @override
  MarkType get markType => MarkType.treemap;

  /// 按节点层级生成样式编码器
  static Encoder<TreeNode<D>> depthStyleEncoder<D>(
    TreeMapDepthStyleBuilder<D> styleBuilder, {
    String fieldName = 'depth',
  }) {
    return Encoder.of(
      fieldName: fieldName,
      accessor: (node, _) => styleBuilder(node, node.depth),
      dim: Dim.style,
    );
  }

  @override
  MarkView<Mark<dynamic>> asView(Context context) =>
      TreeMapView<D>(context, this);

  @override
  Mark<TreeNode<D>> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<TreeNode<D>>> encoders,
    required DataProvider<TreeNode<D>> dataProvider,
  }) {
    return TreeMapMark(
      transformLayout: transformLayout,
      dataProvider: dataProvider as TreeDataProvider<D>,
      style: style,
      id: id,
      coordId: coordId,
      encoders: encoders,
      transforms: transforms,
      tileCache: tileCache,
      dash: dash,
      defaultShape: defaultShape,
      drawEdge: drawEdge,
      edgeStyle: edgeStyle,
      expectedStyleType: expectedStyleType,
      drillController: drillController,
      expansionController: expansionController,
      maxVisibleDepth: maxVisibleDepth,
      label: label,
      onlyDrawLeaf: onlyDrawLeaf,
      lineStyle: lineStyle,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      clip: clip,
      backgroundColor: backgroundColor,
      animation: animation,
      tooltip: tooltip,
    );
  }
}

abstract class TreeMapLayout<RD, VL extends LayoutAttr>
    extends StaticHierarchicalLayout<RD, VL, NoneLayoutAttr> {
  @override
  NoneLayoutAttr generateEdgeAttr(TreeNode<RD> from, TreeNode<RD> to) =>
      NoneLayoutAttr.none;
}
