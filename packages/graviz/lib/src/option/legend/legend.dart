import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align;

export 'legend_item.dart';
export 'legend_page.dart';
export 'legend_title.dart';

enum LegendLayout { wrap, scroll, paged }

enum LegendItemLabelPosition { top, bottom, left, right }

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

class ContinuousLegendSpec extends Equatable {
  final Dim? dim;
  final LegendRange? range;
  final Size size;
  final LabelStyle? labelStyle;
  final String Function(Object? value)? formatter;
  final int sampleCount;

  /// 水平数值图例中显示的刻度。
  final List<num> ticks;

  /// 在水平数值图例上启用范围选择，并按对应的连续通道筛选图形。
  final bool filterable;

  const ContinuousLegendSpec({
    this.dim,
    this.range,
    this.size = const Size(160, 12),
    this.labelStyle,
    this.formatter,
    this.sampleCount = 32,
    this.ticks = const [],
    this.filterable = false,
  }) : assert(sampleCount >= 2);

  @override
  List<Object?> get props => [dim, range, size, labelStyle, formatter, sampleCount, ticks, filterable];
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
  final LegendItemLabelPosition labelPosition;
  final LegendItemBuilder itemBuilder;

  final String Function(Object)? formatter;
  final LegendValueResolver? valueFun;
  final LegendValueFormatter? valueFormatter;
  final Fun3<SeriesKey, bool, LabelStyle>? valueTextStyle;
  final Fun3<SeriesKey, bool, BoxDecoration?>? itemDecoration;
  final EdgeInsets itemPadding;

  /// 分页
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
    this.labelPosition = LegendItemLabelPosition.right,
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
    pageSize,
    pagerGap,
    pager,
    animator,
    preserveSelectionOnDataChange,
  ];
}
