import 'package:graviz/graviz.dart';

const xAxis = AxisSpec(isX: true, align: Align.start, splitLine: SplitLine());

const yAxis = AxisSpec.ofY(align: Align.start, splitLine: SplitLine());

const angleAxis = AxisSpec.ofX(splitLine: SplitLine());

const radiusAxis = AxisSpec.ofY(enable: true, splitLine: SplitLine());

const parallelXAxis = AxisSpec(isX: true, splitLine: null);

const parallelYAxis = AxisSpec(isX: false, splitLine: null);

const parallelAxis = parallelYAxis;

const xNoneAxis = AxisSpec(enable: false, isX: true, line: null, label: null, tick: null);

const yNoneAxis = AxisSpec(enable: false, isX: false, line: null, label: null, tick: null);

const noneAxis = xNoneAxis;

const hiddenXAxis = xNoneAxis;

const hiddenYAxis = yNoneAxis;

const List<AxisSpec> gridAxes = [xAxis, yAxis];

const List<AxisSpec> polarAxes = [angleAxis, radiusAxis];

const List<AxisSpec> radarAxes = [angleAxis, radiusAxis];

const List<AxisSpec> parallelAxes = [parallelAxis];

const List<AxisSpec> noneAxes = [xNoneAxis, yNoneAxis];

const List<AxisSpec> hiddenAxes = noneAxes;

AxisSpec axis(CoordType coordType, AxisDim dim, {bool? enable, bool? splitLine}) {
  final spec = switch (coordType) {
    CoordType.grid => dim == AxisDim.x ? xAxis : yAxis,
    CoordType.polar ||
    CoordType.radar ||
    CoordType.theta ||
    CoordType.helix => dim == AxisDim.angle ? angleAxis : radiusAxis,
    CoordType.parallel => dim == AxisDim.x ? parallelXAxis : parallelYAxis,
    CoordType.calendar || CoordType.custom => dim == AxisDim.x ? xNoneAxis : yNoneAxis,
  };
  return _copyAxisSpec(spec, enable: enable, splitLine: splitLine);
}

AxisSpec axisForEncoder(Coord coord, Encoder encoder, {bool? enable, bool? splitLine}) {
  final dim = encoder.dim.isXPos ? AxisDim.x : AxisDim.y;
  return _copyAxisSpec(
    axisOf(coord, dim, enable: enable, splitLine: splitLine),
    scaleId: encoder.scaleId,
  );
}

AxisSpec axisOf(Coord coord, AxisDim dim, {bool? enable, bool? splitLine}) {
  if (coord is Parallel) {
    final spec = coord.direction == AxisDir.horizontal ? parallelYAxis : parallelXAxis;
    return _copyAxisSpec(spec, enable: enable, splitLine: splitLine);
  }
  return axis(coord.type, dim, enable: enable, splitLine: splitLine);
}

AxisSpec bottomXAxis({String? scaleId, bool? enable, bool? splitLine}) {
  return _copyAxisSpec(xAxis, scaleId: scaleId, enable: enable, splitLine: splitLine, align: Align.start);
}

AxisSpec topXAxis({String? scaleId, bool? enable, bool? splitLine}) {
  return _copyAxisSpec(xAxis, scaleId: scaleId, enable: enable, splitLine: splitLine, align: Align.end);
}

AxisSpec leftYAxis({String? scaleId, bool? enable, bool? splitLine}) {
  return _copyAxisSpec(yAxis, scaleId: scaleId, enable: enable, splitLine: splitLine, align: Align.start);
}

AxisSpec rightYAxis({String? scaleId, bool? enable, bool? splitLine}) {
  return _copyAxisSpec(yAxis, scaleId: scaleId, enable: enable, splitLine: splitLine, align: Align.end);
}

List<AxisSpec> axes(CoordType coordType) {
  return switch (coordType) {
    CoordType.grid => gridAxes,
    CoordType.polar || CoordType.theta || CoordType.helix => polarAxes,
    CoordType.radar => radarAxes,
    CoordType.parallel => parallelAxes,
    CoordType.calendar || CoordType.custom => noneAxes,
  };
}

List<AxisSpec> axesOf(Coord coord) {
  if (coord is Parallel) {
    return coord.direction == AxisDir.horizontal ? [parallelYAxis] : [parallelXAxis];
  }
  return axes(coord.type);
}

List<AxisSpec> completeAxes(Coord coord, List<AxisSpec> customAxes) {
  final result = List<AxisSpec>.of(customAxes);
  for (final spec in axesOf(coord)) {
    if (!_hasAxis(result, spec)) {
      result.add(spec);
    }
  }
  return result;
}

AxisSpec splitLineAxis(AxisSpec axis, {SplitLine splitLine = const SplitLine()}) {
  return _copyAxisSpec(axis, splitLineSpec: splitLine);
}

AxisSpec noSplitLineAxis(AxisSpec axis) {
  return _copyAxisSpec(axis, splitLine: false);
}

AxisSpec outsideTickAxis(AxisSpec axis) {
  final tick = axis.tick?.copyWith(inside: false) ?? const AxisTick(inside: false);
  return _copyAxisSpec(axis, tick: tick);
}

AxisSpec minorTickAxis(AxisSpec axis, {MinorTick minorTick = const MinorTick()}) {
  final tick = axis.tick?.copyWith(minorTick: minorTick) ?? AxisTick(minorTick: minorTick);
  return _copyAxisSpec(axis, tick: tick);
}

bool _hasAxis(List<AxisSpec> axes, AxisSpec target) {
  final scaleId = target.scaleId;
  if (scaleId != null) {
    return axes.any((e) => e.scaleId == scaleId);
  }
  return axes.any((e) => e.isX == target.isX);
}

AxisSpec _copyAxisSpec(
  AxisSpec spec, {
  bool? enable,
  bool? splitLine,
  SplitLine? splitLineSpec,
  AxisTick? tick,
  Align? align,
  String? scaleId,
}) {
  final nextScaleId = scaleId ?? spec.scaleId;
  final nextSplitLine = splitLineSpec ?? (splitLine == null ? spec.splitLine : (splitLine ? const SplitLine() : null));
  if (nextScaleId != null) {
    if (spec.isX) {
      return AxisSpec.ofX(
        enable: enable ?? spec.enable,
        scaleId: nextScaleId,
        title: spec.title,
        line: spec.line,
        label: spec.label,
        tick: tick ?? spec.tick,
        splitLine: nextSplitLine,
        splitArea: spec.splitArea,
        offset: spec.offset,
        align: align ?? spec.align,
        animation: spec.animation,
      );
    }
    return AxisSpec.ofY(
      enable: enable ?? spec.enable,
      scaleId: nextScaleId,
      title: spec.title,
      line: spec.line,
      label: spec.label,
      tick: tick ?? spec.tick,
      splitLine: nextSplitLine,
      splitArea: spec.splitArea,
      offset: spec.offset,
      align: align ?? spec.align,
      animation: spec.animation,
    );
  }
  return AxisSpec(
    enable: enable ?? spec.enable,
    isX: spec.isX,
    title: spec.title,
    line: spec.line,
    label: spec.label,
    tick: tick ?? spec.tick,
    splitLine: nextSplitLine,
    splitArea: spec.splitArea,
    offset: spec.offset,
    align: align ?? spec.align,
    animation: spec.animation,
  );
}
