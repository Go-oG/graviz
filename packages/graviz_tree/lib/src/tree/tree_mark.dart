import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

class TreeMark<D> extends BaseTreeMark<D> {
  final List<Num> center;

  /// 子树投影范围小于此逻辑像素数时仅显示根节点，零表示关闭
  final double minSubtreeExtent;

  TreeMark({
    this.minSubtreeExtent = 0,
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    required super.layout,
    required super.dataProvider,
    super.style,
    super.drawEdge,
    super.onlyDrawLeaf,
    super.maxVisibleDepth,
    super.edgeStyle,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.id,
    super.tooltip,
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
    super.defaultShape,
    super.tileCache = true,
  }) : assert(minSubtreeExtent >= 0),
       assert(maxVisibleDepth == null || maxVisibleDepth >= 0);

  @override
  MarkView asView(Context context) => TreeView<D>(context, this);

  @override
  MarkType get markType => MarkType.tree;

  @override
  Mark<TreeNode<D>> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<TreeNode<D>>> encoders,
    required DataProvider<TreeNode<D>> dataProvider,
  }) {
    return TreeMark<D>(
      id: id,
      backgroundColor: backgroundColor,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider as TreeDataProvider<D>,
      layout: transformLayout,
      drawEdge: drawEdge,
      onlyDrawLeaf: onlyDrawLeaf,
      edgeStyle: edgeStyle,
      style: style,
      expectedStyleType: expectedStyleType,
      center: center,
      clip: clip,
      drillController: drillController,
      expansionController: expansionController,
      lineStyle: lineStyle,
      stateResolver: stateResolver,
      shapeBuilder: shapeBuilder,
      label: label,
      animation: animation,
      tooltip: tooltip,
      transforms: transforms,
      tileCache: tileCache,
      minSubtreeExtent: minSubtreeExtent,
      maxVisibleDepth: maxVisibleDepth,
      dash: dash,
      defaultShape: defaultShape,
    );
  }
}
