import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align;

export 'legend_item.dart';
export 'legend_page.dart';
export 'legend_title.dart';

enum LegendLayout { wrap, scroll, paged }

enum LegendType { auto, discrete, continuous }

typedef LegendIconResolver = ShapeSpec Function(SeriesKey key);
typedef LegendValueResolver = Object? Function(SeriesKey key);
typedef LegendValueFormatter = String Function(Object? value);

class LegendRange extends Equatable {
  final num min;
  final num max;
  final Gradient gradient;

  const LegendRange({
    required this.min,
    required this.max,
    required this.gradient,
  }) : assert(max > min);

  bool get isValid => max > min;

  @override
  List<Object?> get props => [min, max, gradient];
}

/// 连续图例的一端
/// 关闭 [draggable] 可固定这一端
class ContinuousLegendHandle extends Equatable {
  final bool draggable;

  /// 实际宽高 默认沿色带方向宽 5，垂直于色带方向比色带多 8
  final Size? size;
  final BoxDecoration decoration;

  const ContinuousLegendHandle({
    this.draggable = true,
    this.size,
    this.decoration = const BoxDecoration(
      color: Color(0xFF8C949D),
      borderRadius: BorderRadius.all(Radius.circular(3)),
    ),
  });

  @override
  List<Object?> get props => [draggable, size, decoration];
}

class ContinuousLegendSpec extends Equatable {
  final Dim? dim;
  final LegendRange? range;
  final Size? _size;
  final LabelStyle? labelStyle;
  final String Function(Object? value)? formatter;
  final int sampleCount;

  /// 数值图例中显示的刻度，忽略非有限值和越界值
  final List<num> ticks;
  final Color tickColor;
  final double tickWidth;
  final double labelGap;
  final BorderRadius borderRadius;

  /// 启用双端范围选择，按 [dim] 对应的连续通道筛选图形
  final bool filterable;

  /// 默认拖动时仅预览范围，松手后应用筛选。设为 true 时随拖动实时筛选
  final bool filterOnDrag;

  /// 选区之外覆盖在渐变上的颜色
  final Color inactiveColor;

  /// 最小值端，水平时在左侧，垂直时在上方
  final ContinuousLegendHandle startHandle;

  /// 最大值端，水平时在右侧，垂直时在下方
  final ContinuousLegendHandle endHandle;

  const ContinuousLegendSpec({
    this.dim,
    this.range,
    Size? size,
    this.labelStyle,
    this.formatter,
    this.sampleCount = 32,
    this.ticks = const [],
    this.tickColor = const Color(0x50727B84),
    this.tickWidth = 1,
    this.labelGap = 0,
    this.borderRadius = BorderRadius.zero,
    this.filterable = false,
    this.filterOnDrag = false,
    this.inactiveColor = const Color(0xBFFFFFFF),
    this.startHandle = const ContinuousLegendHandle(),
    this.endHandle = const ContinuousLegendHandle(),
  }) : _size = size,
       assert(sampleCount >= 2),
       assert(tickWidth >= 0),
       assert(labelGap >= 0);

  /// 色带的实际宽高 未指定时，竖排图例自动交换默认宽高
  Size get size => _size ?? const Size(160, 12);

  Size sizeFor(AxisDir direction) => _size ?? (direction == AxisDir.vertical ? const Size(12, 160) : size);

  bool get hasDraggableHandle => startHandle.draggable || endHandle.draggable;

  @override
  List<Object?> get props => [
    dim,
    range,
    _size,
    labelStyle,
    formatter,
    sampleCount,
    ticks,
    tickColor,
    tickWidth,
    labelGap,
    borderRadius,
    filterable,
    filterOnDrag,
    inactiveColor,
    startHandle,
    endHandle,
  ];
}

class Legend extends Equatable {
  final bool show;
  final LegendTitle? title;
  final ShapeSpec? icon;
  final LegendType type;
  final ContinuousLegendSpec continuous;

  ///外层布局参数
  final AxisDir direction;
  final Position position;
  final Align align;
  final Offset offset;
  final EdgeInsets margin;
  final BoxDecoration? decoration;
  final EdgeInsets padding;
  final double? maxWidth;
  final double? maxHeight;

  ///Legend Item布局
  final LegendLayout layout;
  final WrapAlignment hAlign;
  final WrapAlignment vAlign;
  final double hGap;
  final double vGap;
  final Position labelPosition;
  final LegendItemBuilder itemBuilder;

  final String Function(Object)? formatter;
  final LegendValueResolver? valueFun;
  final LegendValueFormatter? valueFormatter;
  final Fun3<SeriesKey, bool, LabelStyle>? valueTextStyle;
  final Fun3<SeriesKey, bool, BoxDecoration?>? itemDecoration;
  final EdgeInsets itemPadding;

  /// 分页
  /// 从 0 开始的初始页，首次获得图例数据时限制到实际页数。
  final int initialPage;
  final int pageSize;
  final double pagerGap;
  final LegendPager pager;

  /// 是否保留未显示项状态
  final AnimationSpec? animator;
  final bool preserveSelectionOnDataChange;

  const Legend({
    this.show = true,
    this.icon,
    this.type = LegendType.auto,
    this.continuous = const ContinuousLegendSpec(),
    this.title,
    this.position = Position.top,
    this.align = Align.start,
    this.offset = Offset.zero,
    this.margin = const EdgeInsets.all(0),
    this.maxWidth = 400,
    this.maxHeight = 300,
    this.decoration,
    this.padding = EdgeInsets.zero,
    this.direction = AxisDir.horizontal,
    this.layout = LegendLayout.wrap,
    this.labelPosition = Position.right,
    this.hAlign = WrapAlignment.start,
    this.vAlign = WrapAlignment.start,
    this.hGap = 10,
    this.vGap = 10,
    this.formatter,
    this.valueFun,
    this.valueFormatter,
    this.itemBuilder = const DefaultLegendItemBuilder(),
    this.valueTextStyle,
    this.itemDecoration,
    this.itemPadding = EdgeInsets.zero,
    this.initialPage = 0,
    this.pageSize = 8,
    this.pagerGap = 8,
    this.pager = const DefaultLegendPager(),
    this.animator,
    this.preserveSelectionOnDataChange = true,
  }) : assert(maxWidth == null || maxWidth >= 0),
       assert(maxHeight == null || maxHeight >= 0),
       assert(hGap >= 0),
       assert(vGap >= 0),
       assert(pageSize > 0),
       assert(pagerGap >= 0);

  static const none = Legend(show: false);

  factory Legend.bottom({
    Align align = Align.center,
    ShapeSpec icon = ShapeSpec.rect,
    EdgeInsets margin = const EdgeInsets.only(top: 8),
    double? maxWidth,
    WrapAlignment hAlign = WrapAlignment.center,
    LegendItemBuilder itemBuilder = const DefaultLegendItemBuilder(),
  }) {
    return Legend(
      position: Position.bottom,
      align: align,
      hAlign: hAlign,
      icon: icon,
      margin: margin,
      maxWidth: maxWidth,
      itemBuilder: itemBuilder,
    );
  }

  factory Legend.continuous({
    String? title,
    LabelStyle? titleStyle,
    Dim dim = Dim.style,
    LegendRange? range,
    bool filterable = false,
    bool filterOnDrag = false,
    Position position = Position.top,
    Align align = Align.start,
    EdgeInsets margin = EdgeInsets.zero,
    String Function(Object? value)? formatter,
  }) {
    return Legend(
      type: LegendType.continuous,
      position: position,
      align: align,
      margin: margin,
      title: title == null ? null : DefaultLegendTitle(text: title, style: titleStyle ?? const LabelStyle()),
      continuous: ContinuousLegendSpec(
        dim: dim,
        range: range,
        filterable: filterable,
        filterOnDrag: filterOnDrag,
        formatter: formatter,
      ),
    );
  }

  bool get scroll => layout == LegendLayout.scroll;

  bool get paged => layout == LegendLayout.paged;

  @override
  List<Object?> get props => [
    show,
    icon,
    type,
    position,
    align,
    offset,
    margin,
    maxWidth,
    maxHeight,
    decoration,
    padding,
    layout,
    direction,
    labelPosition,
    hAlign,
    vAlign,
    hGap,
    vGap,
    formatter,
    valueFun,
    valueFormatter,
    itemBuilder,
    valueTextStyle,
    itemDecoration,
    itemPadding,
    continuous,
    title,
    initialPage,
    pageSize,
    pagerGap,
    pager,
    animator,
    preserveSelectionOnDataChange,
  ];
}
