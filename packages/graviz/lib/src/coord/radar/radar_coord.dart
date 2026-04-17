import 'package:graviz/graviz.dart';

typedef RadarValueAccessor = Object? Function(Object? rawData, int index);

class RadarAxis {
  final String name;
  final String? field;
  final RadarValueAccessor? accessor;
  final ScaleSpec scale;
  final AxisSpec? axis;

  const RadarAxis({required this.name, this.field, this.accessor, this.scale = const ScaleSpec(), this.axis});

  const RadarAxis.field(String field, {String? name, ScaleSpec scale = const ScaleSpec(), AxisSpec? axis})
    : this(name: name ?? field, field: field, scale: scale, axis: axis);

  Object? valueOf(DataRow row) {
    final accessor = this.accessor;
    if (accessor != null) {
      return accessor(row.firstRawDataOf, row.index);
    }
    final field = this.field;
    if (field == null || field.isEmpty) {
      return null;
    }
    final raw = row.firstRawDataOf;
    if (raw is Map) {
      return raw[field];
    }
    return row[field];
  }

  AxisSpec axisSpec() => axis ?? AxisSpec.ofY(title: AxisTitle(name));
}

class Radar extends BasicPolar {
  static const axisIndexKey = '__radar_axis_index__';
  static const axisValueKey = '__radar_axis_value__';

  /// 宽表模式下的指标轴定义
  final List<RadarAxis> axes;

  /// 当没有角度轴类别时使用的坐标轴数量
  final int axisCount;

  /// 角度轴参数
  final AxisSpec? angleAxisStyle;

  /// 每根半径轴的参数
  final List<AxisSpec> radiusAxisStyles;

  Radar({
    this.axes = const [],
    this.axisCount = 0,
    this.angleAxisStyle,
    this.radiusAxisStyles = const [],
    super.centerX,
    super.centerY,
    super.innerRadius,
    super.outerRadius,
    super.startAngle,
    super.silent,
    super.splitUseLine = true,
    super.radiusAxisAngle,
    super.clampSize,
    super.round,
    super.brush,
    super.toolTip,
    super.background,
    super.axisStyles,
    super.padding,
    super.width,
    super.height,
    super.id,
    super.transform,
    super.flingBehavior,
  }) : super(sweepAngle: Angle.full);

  @override
  CoordType get type => CoordType.radar;

  @override
  CoordView<Coord> asCoordView(Context context) => RadarCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Radar(
      id: id,
      axes: axes,
      axisCount: axisCount,
      angleAxisStyle: angleAxisStyle,
      radiusAxisStyles: radiusAxisStyles,
      centerX: centerX,
      centerY: centerY,
      innerRadius: innerRadius,
      outerRadius: outerRadius,
      startAngle: startAngle,
      silent: silent,
      splitUseLine: splitUseLine,
      radiusAxisAngle: radiusAxisAngle,
      clampSize: clampSize,
      round: round,
      brush: brush,
      toolTip: toolTip,
      background: background,
      axisStyles: axisStyles,
      padding: padding,
      width: width,
      height: height,
      transform: transform,
      flingBehavior: flingBehavior,
    );
  }

  List<DataRow> expandRows(List<DataRow> rows) {
    if (axes.isEmpty || rows.isEmpty) {
      return rows;
    }
    final result = <DataRow>[];
    var index = 0;
    for (final row in rows) {
      for (var axisIndex = 0; axisIndex < axes.length; axisIndex++) {
        final axis = axes[axisIndex];
        final value = axis.valueOf(row);
        if (value == null) {
          continue;
        }
        final out = DataRow(rawData: row.rawData, index: index);
        TransformUtil.copyAllDims(row, out);
        out[Dim.x] = axis.name;
        out[Dim.y] = value;
        out[axisIndexKey] = axisIndex;
        out[axisValueKey] = value;
        result.add(out);
        index++;
      }
    }
    return result;
  }
}
