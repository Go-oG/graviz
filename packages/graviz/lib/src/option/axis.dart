import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

enum AxisSymbol { none, single, double }

class AxisSpec extends Equatable {
  final bool enable;
  final String? scaleId;
  final bool isX;
  final AxisTitle? title;
  final AxisLine? line;
  final AxisLabel? label;
  final AxisTick? tick;
  final SplitLine? splitLine;
  final SplitArea? splitArea;
  final double offset;
  final Align align;
  final AnimationSpec? animation;

  static String defaultTimeFormat(TimeUnit timeType, DateTime time) {
    if (timeType == TimeUnit.year) {
      return ('${time.year}');
    }
    if (timeType == TimeUnit.month) {
      if (time.month == 1) {
        return ('${time.year}-${time.month}');
      }
      return ('${time.month}');
    }

    if (timeType == TimeUnit.day) {
      if (time.month == 1 && time.day == 1) {
        return '${time.year}-${time.month}-${time.day}';
      }
      return '${time.month}-${time.day}';
    }

    if (timeType == TimeUnit.hour) {
      return ('${time.hour}');
    }
    if (timeType == TimeUnit.minute) {
      return ('${time.hour}-${time.minute}');
    }
    return ('${time.minute}-${time.second}');
  }

  const AxisSpec({
    this.enable = true,
    required this.isX,
    this.title,
    this.line,
    this.label = const AxisLabel(),
    this.tick = const AxisTick(),
    this.splitLine,
    this.splitArea,
    this.offset = 0,
    this.align = Align.center,
    this.animation,
  }) : scaleId = null;

  const AxisSpec.ofId({
    this.enable = true,
    required String this.scaleId,
    this.title,
    this.line,
    this.label = const AxisLabel(),
    this.tick = const AxisTick(),
    this.splitLine,
    this.splitArea,
    this.offset = 0,
    this.align = Align.center,
    this.animation,
  }) : isX = true;

  const AxisSpec.ofX({
    this.enable = true,
    this.scaleId,
    this.title,
    this.line,
    this.label = const AxisLabel(),
    this.tick = const AxisTick(),
    this.splitLine,
    this.splitArea,
    this.offset = 0,
    this.align = Align.center,
    this.animation,
  }) : isX = true;

  const AxisSpec.ofY({
    this.enable = true,
    this.scaleId,
    this.title,
    this.line,
    this.label = const AxisLabel(),
    this.tick = const AxisTick(),
    this.splitLine,
    this.splitArea,
    this.offset = 0,
    this.align = Align.center,
    this.animation,
  }) : isX = false;

  @override
  List<Object?> get props => [title, line, label, tick, splitLine, splitArea, offset, align, animation];
}

enum AngleLabelLayout { auto, tangent, radial, horizontal }

class AxisLabel extends Equatable {
  final bool? inside;

  // 默认会采用标签不重叠的策略间隔显示标签。默认-1
  // 设置成 0 则强制显示所有标签
  // 如设置为 1，表示 隔一个标签显示一个标签;如为 2 则表示隔两个标签显示一个标签，以此类推
  final int interval;

  ///是否隐藏重叠的标签
  final bool hideOverLap;

  final Angle rotate;
  final double padding;

  ///是否显示最左和最右侧的两个label
  final bool? showMinLabel;
  final bool? showMaxLabel;

  ///用于极坐标相关轴
  final AngleLabelLayout layout;

  final LabelStyle? style;
  final LabelStyle? minorStyle;
  final FormatterFun? formatter;

  /// Label 布局占位尺寸
  /// 实际占位会取自动测量尺寸和该值的逐维最大值
  final double? labelExtendSize;

  const AxisLabel({
    this.interval = -1,
    this.layout = AngleLabelLayout.auto,
    this.inside,
    this.rotate = Angle.zero,
    this.padding = 8,
    this.showMinLabel,
    this.showMaxLabel,
    this.hideOverLap = true,
    this.style,
    this.formatter,
    this.minorStyle,
    this.labelExtendSize,
  });

  AxisLabel copyWith({
    int? interval,
    Angle? rotate,
    double? margin,
    double? padding,
    bool? showMinLabel,
    bool? showMaxLabel,
    bool? hideOverLap,
    LabelStyle? style,
    LabelStyle? minorStyle,
    FormatterFun? formatter,
    double? labelExtendSize,
  }) {
    return AxisLabel(
      interval: interval ?? this.interval,
      rotate: rotate ?? this.rotate,
      padding: padding ?? this.padding,
      showMinLabel: showMinLabel ?? this.showMinLabel,
      showMaxLabel: showMaxLabel ?? this.showMaxLabel,
      hideOverLap: hideOverLap ?? this.hideOverLap,
      style: style ?? this.style,
      minorStyle: minorStyle ?? this.minorStyle,
      formatter: formatter ?? this.formatter,
      labelExtendSize: labelExtendSize ?? this.labelExtendSize,
    );
  }

  LabelStyle resolveStyle(ChartTheme theme) {
    if (style != null) {
      return style!;
    }
    return LabelStyle(
      textStyle: TextStyle(color: theme.axisTheme.labelColor, fontSize: theme.axisTheme.labelFontSize),
    );
  }

  LabelStyle resolveMinorStyle(ChartTheme theme) {
    if (minorStyle != null) {
      return minorStyle!;
    }

    return LabelStyle(
      textStyle: TextStyle(color: theme.axisTheme.labelColor, fontSize: theme.axisTheme.labelFontSize),
    );
  }

  @override
  List<Object?> get props => [
    inside,
    layout,
    interval,
    rotate,
    padding,
    showMinLabel,
    showMaxLabel,
    hideOverLap,
    style,
    minorStyle,
    labelExtendSize,
  ];
}

class AxisLine extends Equatable {
  final double width;
  final PaintStyle? style;
  final List<double> dash;
  final AxisSymbol symbol;
  final Size symbolSize;
  final Offset symbolOffset;

  const AxisLine({
    this.width = 1,
    this.symbol = AxisSymbol.none,
    this.symbolSize = const Size.square(16),
    this.symbolOffset = Offset.zero,
    this.dash = const [],
    this.style,
  });

  double get thickness {
    if (width <= 0) {
      return 0;
    }
    return width.toDouble();
  }

  PaintStyle resolveStyle(ChartTheme theme) => style ?? PaintStyle.stroke(strokeColor: theme.axisTheme.axisLineColor);

  @override
  List<Object?> get props => [width, style, symbol, symbolSize, symbolOffset, dash];
}

class AxisTitle extends Equatable {
  final String name;
  final Align align;
  final double nameGap;
  final LabelStyle labelStyle;
  final Angle rotate;

  const AxisTitle(
    this.name, {
    this.align = Align.end,
    this.nameGap = 8,
    this.labelStyle = const LabelStyle(),
    this.rotate = Angle.zero,
  });

  const AxisTitle.ofY(
    this.name, {
    this.align = Align.center,
    this.nameGap = 8,
    this.labelStyle = const LabelStyle(),
    this.rotate = const Angle.degrees(-90),
  });

  @override
  List<Object?> get props => [name, align, nameGap, labelStyle, rotate];

  AxisTitle copyWith({String? name, Align? align, double? nameGap, LabelStyle? labelStyle, Angle? rotate}) {
    return AxisTitle(
      name ?? this.name,
      align: align ?? this.align,
      nameGap: nameGap ?? this.nameGap,
      labelStyle: labelStyle ?? this.labelStyle,
      rotate: rotate ?? this.rotate,
    );
  }
}

class AxisTick extends Equatable {
  final bool inside;
  final MainTick tick;
  final MinorTick? minorTick;

  const AxisTick({this.inside = true, this.tick = const MainTick(), this.minorTick});

  @override
  List<Object?> get props => [inside, tick, minorTick];

  double get maxTickSize => math.max(tickSize, minorSize);

  double get tickSize {
    return tick.length.toDouble();
  }

  double get minorSize {
    var tick = minorTick;
    if (tick == null) {
      return 0;
    }
    return tick.length.toDouble();
  }

  AxisTick copyWith({bool? inside, MainTick? tick, MinorTick? minorTick}) {
    return AxisTick(inside: inside ?? this.inside, tick: tick ?? this.tick, minorTick: minorTick ?? this.minorTick);
  }
}

class MainTick extends Equatable {
  final bool inside;

  ///坐标轴刻度的显示间隔，只在类目轴中有效
  /// <=0时显示所有Tick
  /// 1 隔一个Tick显示一个Tick
  /// 2 隔两个Tick显示一个Tick，以此类推
  final int interval;
  final double length;
  final PaintStyle? style;

  const MainTick({this.length = 4, this.style, this.interval = -1, this.inside = true});

  @override
  List<Object?> get props => [inside, interval, length, style];

  PaintStyle resolveStyle(ChartTheme theme) {
    if (style != null) {
      return style!;
    }
    return PaintStyle.from(theme.axisTheme.tickColor, StyleType.side);
  }
}

class MinorTick extends MainTick {
  final int count;

  const MinorTick({this.count = 5, super.length, super.style, super.interval});

  @override
  List<Object?> get props => [...super.props, count];
}

class SplitArea extends Equatable {
  final int interval;
  final PaintStyle? s1;
  final PaintStyle? s2;
  final Fun2<ScaleBand, PaintStyle>? styleFun;

  const SplitArea({this.interval = -1, this.s1, this.s2, this.styleFun});

  @override
  List<Object?> get props => [interval, s1, s2];

  PaintStyle getStyle(ChartTheme theme, ScaleBand band) {
    if (styleFun != null) {
      return styleFun!.call(band);
    }

    if (band.index % 2 == 0) {
      if (s1 != null) {
        return s1!;
      }
    } else {
      if (s2 != null) {
        return s2!;
      }
    }

    final colors = theme.axisTheme.splitAreaColors;
    if (colors.isEmpty) {
      return const PaintStyle.fill(fillColor: Color(0x08000000));
    }
    if (colors.length == 1) {
      return PaintStyle.from(colors.first, StyleType.fill);
    }

    return PaintStyle.from(colors[band.index % colors.length], StyleType.fill);
  }

  bool get styleIsStable => styleFun == null;
}

class SplitLine extends Equatable {
  final int interval;
  final List<double> dash;
  final PaintStyle? s1;
  final PaintStyle? s2;
  final Fun2<ScaleData, PaintStyle>? styleFun;

  const SplitLine({this.dash = const [], this.interval = -1, this.s1, this.s2, this.styleFun});

  factory SplitLine.dashed({
    List<double> dash = const [3, 3],
    int interval = -1,
    Color color = const Color(0xFFE8EBEF),
    double width = 1,
  }) {
    final style = PaintStyle.stroke(strokeColor: color, strokeWidth: width);
    return SplitLine(dash: dash, interval: interval, s1: style, s2: style);
  }

  factory SplitLine.solid({
    int interval = -1,
    Color color = const Color(0xFFE8EBEF),
    double width = 1,
  }) {
    final style = PaintStyle.stroke(strokeColor: color, strokeWidth: width);
    return SplitLine(interval: interval, s1: style, s2: style);
  }

  PaintStyle getStyle(ChartTheme theme, ScaleData tick) {
    if (styleFun != null) {
      return styleFun!.call(tick);
    }

    if (tick.index % 2 == 0) {
      if (s1 != null) {
        return s1!;
      }
    } else {
      if (s2 != null) {
        return s2!;
      }
    }
    final colors = theme.axisTheme.splitLineColors;
    if (colors.isEmpty) {
      return const PaintStyle.fill(fillColor: Color(0x08000000));
    }
    if (colors.length == 1) {
      return PaintStyle.from(colors.first, StyleType.side);
    }

    return PaintStyle.from(colors[tick.index % colors.length], StyleType.side);
  }

  bool get styleIsStable => styleFun == null;

  @override
  List<Object?> get props => [interval, dash, s1];
}
