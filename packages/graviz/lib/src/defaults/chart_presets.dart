import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 常见图表类型的开箱即用构建入口
///
/// 内部仍返回标准 [ChartOption]，便于按需无缝过渡到完整自定义配置。
abstract final class Charts {
  /// 柱状图 / 条形图
  static ChartOption bar<D>({
    required Iterable<D> data,
    required ValueGetter<D> x,
    required ValueGetter<D> y,
    ValueGetter<D>? color,
    bool horizontal = false,
    bool stacked = false,
    bool grouped = false,
    String? xTitle,
    String? yTitle,
    FormatterFun? xFormat,
    FormatterFun? yFormat,
    List<Color>? palette,
    DataLabel? label,
    Tooltip? toolTip = const Tooltip(),
    Legend? legend,
    ChartTitle? title,
    List<Interaction>? interactions,
    EdgeInsets padding = const EdgeInsets.all(16),
    ChartTheme theme = ChartTheme.light,
    AnimationSpec? animation,
  }) {
    final resolvedTheme = palette == null ? theme : theme.copyWith(palette: palette);
    final transforms = <MarkTransform>[
      if (stacked) const StackMarkTransform(),
      if (grouped) const DodgeTransform(),
    ];
    return ChartOption.single(
      coord: Cartesian.axes(
        xTitle: xTitle,
        yTitle: yTitle,
        xFormat: xFormat,
        yFormat: yFormat,
        transposed: horizontal,
      ),
      mark: IntervalMark<D>(
        dataProvider: data.asDataProvider(),
        encoders: [
          xOf<D>(x, fieldName: xTitle),
          yOf<D>(y, fieldName: yTitle),
          if (color != null) styleOf<D>(color),
          if (color != null && (stacked || grouped)) seriesOf<D>(color),
        ],
        transforms: transforms.isEmpty ? null : transforms,
        label: label,
      ),
      title: title,
      legend: legend,
      toolTip: toolTip,
      interactions: interactions ?? Interactions.basic(shared: stacked || grouped),
      padding: padding,
      theme: resolvedTheme,
      animation: animation,
    );
  }

  /// 折线图 / 面积图
  static ChartOption line<D>({
    required Iterable<D> data,
    required ValueGetter<D> x,
    required ValueGetter<D> y,
    ValueGetter<D>? series,
    bool smooth = false,
    bool area = false,
    bool showPoints = false,
    double pointSize = 6,
    String? xTitle,
    String? yTitle,
    FormatterFun? xFormat,
    FormatterFun? yFormat,
    List<Color>? palette,
    Tooltip? toolTip = const Tooltip(),
    Legend? legend,
    ChartTitle? title,
    List<Interaction>? interactions,
    EdgeInsets padding = const EdgeInsets.all(16),
    ChartTheme theme = ChartTheme.light,
    AnimationSpec? animation,
  }) {
    final resolvedTheme = palette == null ? theme : theme.copyWith(palette: palette);
    final provider = data.asDataProvider();
    final lineStyle = smooth ? const MonotoneXCurve(smooth: 0.45) : const NormalLineStyle();
    final baseEncoders = <Encoder<D>>[
      xOf<D>(x, fieldName: xTitle),
      yOf<D>(y, fieldName: yTitle),
      if (series != null) styleOf<D>(series),
      if (series != null) seriesOf<D>(series),
    ];

    final marks = <Mark>[
      if (area)
        AreaMark<D>(
          dataProvider: provider,
          lineStyle: lineStyle,
          encoders: baseEncoders,
        ),
      LineMark<D>(
        dataProvider: provider,
        lineStyle: lineStyle,
        encoders: baseEncoders,
      ),
      if (showPoints)
        PointMark<D>(
          dataProvider: provider,
          encoders: [...baseEncoders, ...sizeValue<D>(pointSize)],
        ),
    ];

    return ChartOption(
      coord: [
        Cartesian.axes(
          xTitle: xTitle,
          yTitle: yTitle,
          xFormat: xFormat,
          yFormat: yFormat,
        ),
      ],
      marks: marks,
      title: title,
      legend: legend,
      toolTip: toolTip,
      interactions: interactions ?? Interactions.basic(shared: true, crosshair: Crosshair.x),
      padding: padding,
      theme: resolvedTheme,
      animation: animation,
    );
  }

  /// 饼图（设置 innerRadius > 0 即为环形图，也可用 [donut]）
  static ChartOption pie<D>({
    required Iterable<D> data,
    required ValueGetter<D> category,
    required ValueGetter<D> value,
    double innerRadius = 0,
    double outerRadius = 0.85,
    String? centerText,
    double centerTextSize = 18,
    Color centerTextColor = const Color(0xFF1D212A),
    List<Color>? palette,
    DataLabel? label,
    Tooltip? toolTip = const Tooltip(),
    Legend? legend,
    ChartTitle? title,
    List<Interaction>? interactions,
    EdgeInsets padding = const EdgeInsets.all(16),
    ChartTheme theme = ChartTheme.light,
    AnimationSpec? animation,
  }) {
    final resolvedTheme = palette == null ? theme : theme.copyWith(palette: palette);
    const pieCoordId = 'pie';
    const centerCoordId = 'pie_center';
    return ChartOption(
      coord: [
        Theta(
          id: pieCoordId,
          innerRadius: innerRadius <= 0 ? Num.zero : Num.percent(innerRadius),
          outerRadius: Num.percent(outerRadius),
          padding: EdgeInsets.zero,
          axisStyles: noneAxes,
        ),
        if (centerText != null) Cartesian.noAxes(id: centerCoordId),
      ],
      marks: [
        IntervalMark<D>(
          coordId: pieCoordId,
          clip: false,
          dataProvider: data.asDataProvider(),
          encoders: [
            yOf<D>(value, scale: const ScaleSpec(nice: false)),
            styleOf<D>(category),
          ],
          transforms: const [StackMarkTransform(groupBy: [])],
          label: label,
        ),
        if (centerText != null)
          TextMark.center(
            centerText,
            coordId: centerCoordId,
            fontSize: centerTextSize,
            color: centerTextColor,
          ),
      ],
      title: title,
      legend: legend ?? Legend.bottom(),
      toolTip: toolTip,
      interactions: interactions ?? Interactions.basic(shared: false),
      padding: padding,
      theme: resolvedTheme,
      animation: animation,
    );
  }

  /// 环形图（[pie] 的语义别名，默认内径 0.58）
  static ChartOption donut<D>({
    required Iterable<D> data,
    required ValueGetter<D> category,
    required ValueGetter<D> value,
    double innerRadius = 0.58,
    double outerRadius = 0.85,
    String? centerText,
    double centerTextSize = 18,
    Color centerTextColor = const Color(0xFF1D212A),
    List<Color>? palette,
    DataLabel? label,
    Tooltip? toolTip = const Tooltip(),
    Legend? legend,
    ChartTitle? title,
    List<Interaction>? interactions,
    EdgeInsets padding = const EdgeInsets.all(16),
    ChartTheme theme = ChartTheme.light,
    AnimationSpec? animation,
  }) => pie<D>(
    data: data,
    category: category,
    value: value,
    innerRadius: innerRadius,
    outerRadius: outerRadius,
    centerText: centerText,
    centerTextSize: centerTextSize,
    centerTextColor: centerTextColor,
    palette: palette,
    label: label,
    toolTip: toolTip,
    legend: legend,
    title: title,
    interactions: interactions,
    padding: padding,
    theme: theme,
    animation: animation,
  );

  /// 雷达图
  static ChartOption radar<D>({
    required Iterable<D> data,
    required List<Object> categories,
    required ValueGetter<D> axis,
    required ValueGetter<D> value,
    ValueGetter<D>? series,
    bool filled = false,
    bool showPoints = true,
    bool polygonGrid = false,
    double outerRadius = 0.85,
    ScaleSpec? valueScale,
    List<Color>? palette,
    Tooltip? toolTip = const Tooltip(),
    Legend? legend,
    ChartTitle? title,
    List<Interaction>? interactions,
    EdgeInsets padding = const EdgeInsets.all(16),
    ChartTheme theme = ChartTheme.light,
    AnimationSpec? animation,
  }) {
    final resolvedTheme = palette == null ? theme : theme.copyWith(palette: palette);
    final provider = data.asDataProvider();
    final xEncoder = xOf<D>(axis, scale: radarScale(categories));
    final yEncoder = yOf<D>(value, scale: valueScale);
    final seriesEncoder = series == null ? null : seriesOf<D>(series);
    final styleEncoder = series == null ? null : styleOf<D>(series);

    return ChartOption(
      coord: [
        Polar(
          outerRadius: Num.percent(outerRadius),
          splitUseLine: polygonGrid,
          axisStyles: [
            AxisSpec.ofX(tick: null, splitLine: SplitLine.solid()),
            AxisSpec.ofY(tick: null, label: const AxisLabel(inside: true), splitLine: SplitLine.solid()),
          ],
        ),
      ],
      marks: [
        if (filled)
          AreaMark<D>(
            dataProvider: provider,
            closed: true,
            encoders: [
              xEncoder,
              Encoder<D>.of(dim: Dim.y, accessor: (row, _) => [0, value(row)], scale: valueScale),
              ?seriesEncoder,
              ?styleEncoder,
              opacityValue<D>(0.35),
            ],
          ),
        LineMark<D>(
          dataProvider: provider,
          closed: true,
          encoders: [
            xEncoder,
            yEncoder,
            ?seriesEncoder,
            ?styleEncoder,
          ],
        ),
        if (showPoints)
          PointMark<D>(
            dataProvider: provider,
            encoders: [
              xEncoder,
              yEncoder,
              ?seriesEncoder,
              ?styleEncoder,
              ...sizeValue<D>(6),
            ],
          ),
      ],
      title: title,
      legend: legend,
      toolTip: toolTip,
      interactions: interactions ?? Interactions.basic(shared: false),
      padding: padding,
      theme: resolvedTheme,
      animation: animation,
    );
  }
}
