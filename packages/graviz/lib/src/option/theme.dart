import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

final class ChartTheme extends Equatable {
  final DoubleRange sizeRange;
  final List<Color> palette;
  final Pair<Duration, Duration> delayRange;
  final Pair<Duration, Duration> animDurationRange;

  final List<ShapeSpec> shapeTypes;
  final AxisTheme axisTheme;
  final StateResolver resolver;

  final LabelStyle titleStyle;
  final LabelStyle legendTextStyle;
  final LabelStyle labelStyle;

  final TextStyle tooltipTextStyle;
  final TextStyle tooltipTitleStyle;

  final Size legendIconSize;
  final Color tooltipBackground;
  final Color background;
  final Color plotBackground;

  const ChartTheme({
    required this.palette,
    required this.axisTheme,
    required this.background,
    required this.plotBackground,
    required this.tooltipBackground,
    required this.resolver,
    required this.titleStyle,
    required this.legendTextStyle,
    required this.labelStyle,
    required this.tooltipTextStyle,
    required this.tooltipTitleStyle,
    this.sizeRange = const Range<double>(4, 16),
    this.shapeTypes = ShapeSpec.kNormalList,
    this.delayRange = const Pair(Duration.zero, Duration(seconds: 1)),
    this.animDurationRange = const Pair(Duration(milliseconds: 300), Duration(milliseconds: 600)),
    this.legendIconSize = const Size(8, 8),
  });

  static const light = ChartTheme(
    palette: [
      Color(0xFF5484F8),
      Color(0xFF5FC9CB),
      Color(0xFFE49460),
      Color(0xFFD188F9),
      Color(0xFF8467F7),
      Color(0xFF7AC651),
      Color(0xFFB99844),
      Color(0xFFF28DCA),
      Color(0xFF5294B4),
      Color(0xFF5BC67D),
      Color(0xFFAFBF43),

      Color(0xFF9B5CFF),
      Color(0xFFFF8A00),
      Color(0xFF00C2FF),
      Color(0xFFE040FB),
    ],
    axisTheme: AxisTheme.lightAxis,
    background: Color(0xffffffff),
    plotBackground: Color(0x00000000),
    tooltipBackground: Color(0xFFFFFFFF),
    resolver: StateResolvers.defaultResolver,
    titleStyle: LabelStyle(textStyle: TextStyle(color: Color(0xff111111))),
    legendTextStyle: LabelStyle(textStyle: TextStyle(color: Color(0xff111111))),
    labelStyle: LabelStyle(textStyle: TextStyle(color: Color(0xff111111))),
    tooltipTextStyle: TextStyle(color: Color(0xff111111)),
    tooltipTitleStyle: TextStyle(color: Color(0xff111111)),
  );

  static const dark = ChartTheme(
    palette: [
      Color(0xff4dabf7),
      Color(0xffff7f50),
      Color(0xff4cd964),
      Color(0xffbb86fc),
      Color(0xffff70a6),
      Color(0xff00bcd4),
      Color(0xffffeb3b),
      Color(0xff8bc34a),
      Color(0xffff6181),
      Color(0xff03a9f4),
      Color(0xffff80ab),
      Color(0xff33cccc),
      Color(0xffff99cc),
      Color(0xffbada55),
      Color(0xffff4466),
      Color(0xff00cc99),
      Color(0xffffaa33),
      Color(0xff66bbff),
      Color(0xffff3366),
      Color(0xff33dd88),
    ],
    axisTheme: AxisTheme.darkAxis,
    background: Color(0xff121212),
    plotBackground: Color(0xff1c1c1c),
    tooltipBackground: Color(0xff333333),
    resolver: StateResolvers.defaultResolver,
    titleStyle: LabelStyle(textStyle: TextStyle(color: Color(0xffffffff))),
    legendTextStyle: LabelStyle(textStyle: TextStyle(color: Color(0xffeeeeee))),
    labelStyle: LabelStyle(textStyle: TextStyle(color: Color(0xffeeeeee))),
    tooltipTextStyle: TextStyle(color: Color(0xffeeeeee)),
    tooltipTitleStyle: TextStyle(color: Color(0xffeeeeee)),
  );

  Color getSeriesColor(int index) {
    index = index % (palette.length);
    return palette[index];
  }

  ChartTheme copyWith({
    DoubleRange? sizeRange,
    List<Color>? palette,
    Pair<Duration, Duration>? delayRange,
    Pair<Duration, Duration>? animDurationRange,
    List<ShapeSpec>? shapeTypes,
    AxisTheme? axisTheme,
    StateResolver? resolver,
    LabelStyle? titleStyle,
    LabelStyle? legendTextStyle,
    LabelStyle? labelStyle,
    TextStyle? tooltipTextStyle,
    TextStyle? tooltipTitleStyle,
    Size? legendIconSize,
    Color? tooltipBackground,
    Color? background,
    Color? plotBackground,
  }) {
    return ChartTheme(
      sizeRange: sizeRange ?? this.sizeRange,
      palette: palette ?? this.palette,
      delayRange: delayRange ?? this.delayRange,
      animDurationRange: animDurationRange ?? this.animDurationRange,
      shapeTypes: shapeTypes ?? this.shapeTypes,
      axisTheme: axisTheme ?? this.axisTheme,
      resolver: resolver ?? this.resolver,
      titleStyle: titleStyle ?? this.titleStyle,
      legendTextStyle: legendTextStyle ?? this.legendTextStyle,
      labelStyle: labelStyle ?? this.labelStyle,
      tooltipTextStyle: tooltipTextStyle ?? this.tooltipTextStyle,
      legendIconSize: legendIconSize ?? this.legendIconSize,
      tooltipBackground: tooltipBackground ?? this.tooltipBackground,
      background: background ?? this.background,
      plotBackground: plotBackground ?? this.plotBackground,
      tooltipTitleStyle: tooltipTitleStyle ?? this.tooltipTitleStyle,
    );
  }

  @override
  List<Object?> get props => [
    palette,
    axisTheme,
    background,
    plotBackground,
    tooltipBackground,
    tooltipTextStyle,
    resolver,
    labelStyle,
    legendTextStyle,
    titleStyle,
  ];
}

class AxisTheme {
  final Color axisLineColor;
  final double axisLineWidth;

  final Color tickColor;
  final double tickWidth;
  final double tickLength;

  final Color labelColor;
  final double labelFontSize;

  final Color titleColor;
  final double titleFontSize;

  final Color gridColor;
  final double gridWidth;

  final List<Color> splitAreaColors;
  final List<Color> splitLineColors;

  const AxisTheme({
    required this.axisLineColor,
    required this.axisLineWidth,
    required this.tickColor,
    required this.tickWidth,
    required this.tickLength,
    required this.labelColor,
    required this.labelFontSize,
    required this.titleColor,
    required this.titleFontSize,
    required this.gridColor,
    required this.gridWidth,
    required this.splitAreaColors,
    required this.splitLineColors,
  });

  static const lightAxis = AxisTheme(
    axisLineColor: Color(0xFF000000),
    axisLineWidth: 1.0,
    tickColor: Color(0xFF000000),
    tickWidth: 1.0,
    tickLength: 4.0,
    labelColor: Color(0xFF000000),
    labelFontSize: 11.0,
    titleColor: Color(0xFF000000),
    titleFontSize: 12.0,
    gridColor: Color(0xFFEAEAEA),
    gridWidth: 1.0,
    splitAreaColors: [Color(0x08000000), Color(0x00000000)],
    splitLineColors: [Color(0xFFF2F2F2)],
  );

  static const darkAxis = AxisTheme(
    axisLineColor: Color(0xFF434343),
    axisLineWidth: 1.0,
    tickColor: Color(0xFF595959),
    tickWidth: 1.0,
    tickLength: 4.0,
    labelColor: Color(0xFFD9D9D9),
    labelFontSize: 11.0,
    titleColor: Color(0xFFF0F0F0),
    titleFontSize: 12.0,
    gridColor: Color(0xFF303030),
    gridWidth: 1.0,
    splitAreaColors: [Color(0x00FFFFFF), Color(0x0DFFFFFF)],
    splitLineColors: [Color(0xFF303030)],
  );
}
