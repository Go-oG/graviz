import 'package:graviz/graviz.dart';

/// 连接标记
///
/// 每一行数据会生成一条从起点到终点的连接线。输入行通常需要同时给出
/// x 方向和 y 方向的位置范围，例如 `x0/x1` 与 `y0/y1`。位置数据也可以
/// 使用 `x0/x`、`x/x1` 或只给 `x` 的形式，y 方向同理。只给单个位置时，
/// 内部会把起点和终点视为同一个位置
///
/// 编码完成后，最终需要的数据格式是每个 [Datum] 都带有 [Datum.xList] 和
/// [Datum.yList]。这里分别取两个列表的第一个和最后一个 [DatumPosition]，
/// 组成 `startX/startY` 与 `endX/endY`，再交给 [LinkLayoutAttr] 转成
/// [LinkShape] 绘制
class LinkMark<D> extends PointMark<D> {
  /// 是否在终点绘制箭头
  final bool arrow;

  /// 箭头大小，支持固定像素值、百分比字符串或 [LinkArrowSize]
  final Num arrowSize;

  /// `vhv` 形状的中段位置比例，极坐标下也用于控制中间圆弧半径
  final double cornerRatio;

  LinkMark({
    required super.encoders,
    required super.dataProvider,
    this.arrow = false,
    this.arrowSize = const Num.percent(0.4),
    this.cornerRatio = 1 / 3,
    super.dash,
    super.transforms,
    super.tooltip,
    super.animation,
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.expectedStyleType = StyleType.side,
    super.stateResolver,
    super.defaultShape = const EmptyShapeSpec('link'),
    super.expectedCoordType,
    super.shapeBuilder,
  }) : super(layoutTransform: const LinkLayout());

  @override
  MarkView asView(Context context) => NormalMarkView<LinkMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return LinkMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      arrow: arrow,
      arrowSize: arrowSize,
      cornerRatio: cornerRatio,
      dash: dash,
      transforms: rawInputTransforms,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
      shapeBuilder: shapeBuilder,
      defaultShape: defaultShape,
      expectedCoordType: expectedCoordType,
    );
  }

  @override
  MarkType get markType => MarkType.link;

  @override
  StyleType get expectedStyleType => StyleType.side;

  @override
  PaintStyle defaultNodeStyle(MarkElement node) {
    if (node is LeafElement) {
      final color = node.context.option.theme.getSeriesColor(node.datum.pickSeriesValue().index);
      return PaintStyle.stroke(strokeColor: color);
    }
    return super.defaultNodeStyle(node);
  }

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeIdentityYTransform(), const MaybeIdentityXTransform(), const MaybeSeriesTransform()];
  }
}
