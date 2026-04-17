import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class RadarCoordView extends BasicPolarView<Radar> {
  RadarCoordView(super.context, super.coord);

  static const _fallbackAngleAxisKey = 'radar:fallback:angle';
  static const _fallbackRadiusAxisKey = 'radar:fallback:radius';

  final List<AxisView> _axisViews = [];
  final List<RadarRadiusAxisView> _radiusAxisViews = [];
  final List<Scale> _radarAxisScales = [];
  final Encoder _radarAngleEncoder = const NoneEncoder(dim: Dim.x);
  final Encoder _radarRadiusEncoder = const NoneEncoder(dim: Dim.y);

  @override
  void initAxisIfNeed() {
    _clearRadarAxes();
    syncRadarAxisScales();

    final bindings = _coordPositionBindings();
    final fallbackMark = _firstCoordMark();
    final angleBinding =
        _firstBinding(bindings, (binding) => binding.encoder.dim.isXPos) ??
        (coord.axes.isNotEmpty && fallbackMark != null
            ? ScaleBinding(mark: fallbackMark, encoder: _radarAngleEncoder)
            : null);
    final radiusBindings = bindings.where((binding) => binding.encoder.dim.isYPos).toList();
    final radiusBindingList = <ScaleBinding>[
      if (radiusBindings.isEmpty && coord.axes.isNotEmpty && fallbackMark != null)
        ScaleBinding(mark: fallbackMark, encoder: _radarRadiusEncoder)
      else
        ...radiusBindings,
    ];
    final nextViews = <AxisView>[];

    if (angleBinding != null) {
      final angleAxis = RadarAngleAxisView(context, this, angleBinding);
      axisViewMap[_scaleKeyOf(angleBinding) ?? _fallbackAngleAxisKey] = angleAxis;
      nextViews.add(angleAxis);
      addViewInner(angleAxis, relayout: false);
    }

    if (radiusBindingList.isNotEmpty) {
      final count = radarAxisCount;
      for (var i = 0; i < count; i++) {
        final radiusBinding = radiusBindingList[i.clamp(0, radiusBindingList.length - 1)];
        final radiusAxis = RadarRadiusAxisView(context, this, radiusBinding);
        radiusAxis.radarAxisIndex = i;
        radiusAxis.axisIndex
          ..index = i
          ..total = count;

        _radiusAxisViews.add(radiusAxis);
        nextViews.add(radiusAxis);
        addViewInner(radiusAxis, relayout: false);
        final scaleKey = _scaleKeyOf(radiusBinding) ?? _fallbackRadiusAxisKey;
        axisViewMap.putIfAbsent(scaleKey, () => radiusAxis);
      }
    }

    _axisViews.addAll(nextViews);
    assignDefaultAxisSpecs(nextViews);
    onAllocateAxisIndex(nextViews);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    syncRadarAxisScales();
    super.onLayout(reason, changed, bounds);
  }

  @override
  AxisView onBuildAxisView(ScaleBinding binding) {
    if (binding.isXPos) {
      return RadarAngleAxisView(context, this, binding);
    }
    return RadarRadiusAxisView(context, this, binding);
  }

  @override
  Encoder? encoderOf(Mark mark, Dim dim) {
    final encoder = super.encoderOf(mark, dim);
    if (encoder != null || coord.axes.isEmpty) {
      return encoder;
    }
    if (dim.isXPos) {
      return _radarAngleEncoder;
    }
    if (dim.isYPos) {
      return _radarRadiusEncoder;
    }
    return null;
  }

  @override
  List<AxisView> get axisViewList => List.unmodifiable(_axisViews);

  AxisSpec axisSpecOf(RadarRadiusAxisView axis) {
    final radarAxis = _radarAxisAt(axis.radarAxisIndex);
    if (radarAxis != null) {
      return radarAxis.axisSpec();
    }

    final specs = _radiusAxisSpecs;
    final scaleId = axis.encoder.scaleId;
    if (scaleId != null && scaleId.isNotEmpty) {
      for (final spec in specs) {
        if (spec.scaleId == scaleId) {
          return spec;
        }
      }
    }

    if (axis.radarAxisIndex < specs.length) {
      return specs[axis.radarAxisIndex];
    }

    return _defaultRadiusAxis(axis);
  }

  AxisSpec? get angleAxisSpec {
    final angleAxisStyle = coord.angleAxisStyle;
    if (angleAxisStyle != null) {
      return angleAxisStyle;
    }
    for (final spec in coord.axisStyles) {
      if (spec.isX) {
        return spec;
      }
    }
    return null;
  }

  bool hasExplicitRadiusAxisSpec(RadarRadiusAxisView axis) {
    if (_radarAxisAt(axis.radarAxisIndex) != null) {
      return true;
    }
    final specs = _radiusAxisSpecs;
    if (axis.radarAxisIndex < specs.length) {
      return true;
    }
    final scaleId = axis.encoder.scaleId;
    return scaleId != null && scaleId.isNotEmpty && specs.any((spec) => spec.scaleId == scaleId);
  }

  List<double> get radarAxisSlots {
    final count = radarAxisCount;
    if (coord.axisCount > 0) {
      return _evenSlots(count);
    }

    final angleAxis = _angleAxisView;
    final scale = angleAxis?.axisScale;
    final domain = scale?.domain;
    if (scale != null && domain != null && domain.length == count) {
      final slots = <double>[];
      for (final value in domain) {
        final mapped = ScaleAdapter.mapPosition(scale, value);
        if (mapped != null && mapped.isFinite) {
          slots.add(mapped.clamp(0.0, 1.0));
        }
      }
      if (slots.isNotEmpty) {
        return slots;
      }
    }

    return _evenSlots(count);
  }

  int get radarAxisCount {
    var count = coord.axisCount;
    count = math.max(count, coord.axes.length);
    final angleCount = _angleAxisView?.axisScale?.domain.length ?? 0;
    count = math.max(count, angleCount);
    count = math.max(count, _radiusAxisSpecs.length);
    count = math.max(count, _coordPositionBindings().where((binding) => binding.encoder.dim.isYPos).length);
    return math.max(count, 1);
  }

  double radarAxisSlotAt(int index) {
    final slots = radarAxisSlots;
    if (slots.isEmpty) {
      return 0;
    }
    return slots[index.clamp(0, slots.length - 1)];
  }

  Scale? radarAxisScaleAt(int index) {
    if (index < 0 || index >= _radarAxisScales.length) {
      return null;
    }
    return _radarAxisScales[index];
  }

  Offset? pickRadarPosition(Datum datum) {
    final axisIndex = datum.rowDimData(Radar.axisIndexKey);
    final value = datum.rowDimData(Radar.axisValueKey);
    if (axisIndex is! int || value == null) {
      return null;
    }
    final scale = radarAxisScaleAt(axisIndex);
    if (scale == null) {
      return null;
    }
    final mapped = ScaleAdapter.mapPosition(scale, value);
    if (mapped == null || !mapped.isFinite) {
      return null;
    }
    return Offset(radarAxisSlotAt(axisIndex), mapped.clamp(0.0, 1.0));
  }

  @override
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) {
    return [
      IndicatorValue(kind: AxisDim.angle, value: ctx.resolvedNormalized.dx),
      IndicatorValue(kind: AxisDim.radius, value: ctx.resolvedNormalized.dy),
    ];
  }

  void _clearRadarAxes() {
    for (final axis in _axisViews) {
      removeView(axis, relayout: false);
      axis.dispose();
    }
    _axisViews.clear();
    _radiusAxisViews.clear();
    axisViewMap.clear();
  }

  void syncRadarAxisScales() {
    if (coord.axes.isEmpty) {
      _radarAxisScales.clear();
      return;
    }
    final values = List.generate(coord.axes.length, (_) => UniqueList<Object>());
    for (final entry in context.dataManager.markDataMap.entries) {
      if (!identical(context.viewManager.coordViewOfMark(entry.key), this)) {
        continue;
      }
      for (final datum in entry.value.datumList) {
        final axisIndex = datum.rowDimData(Radar.axisIndexKey);
        final value = datum.rowDimData(Radar.axisValueKey);
        if (axisIndex is! int || value == null || axisIndex < 0 || axisIndex >= values.length) {
          continue;
        }
        values[axisIndex].add(value);
      }
    }

    _radarAxisScales
      ..clear()
      ..addAll([
        for (var i = 0; i < coord.axes.length; i++)
          PositionScaleInfer.inferScale(context, null, Dim.y, values[i], coord.axes[i].scale),
      ]);
  }

  List<ScaleBinding> _coordPositionBindings() {
    final result = <ScaleBinding>[];
    for (final mark in context.marks) {
      if (!identical(context.viewManager.coordViewOfMark(mark), this)) {
        continue;
      }
      for (final encoder in mark.encoders) {
        if (encoder.dim.isXPos || encoder.dim.isYPos) {
          result.add(ScaleBinding(mark: mark, encoder: encoder));
        }
      }
    }
    return result;
  }

  ScaleBinding? _firstBinding(List<ScaleBinding> bindings, bool Function(ScaleBinding binding) test) {
    for (final binding in bindings) {
      if (test(binding)) {
        return binding;
      }
    }
    return null;
  }

  Mark? _firstCoordMark() {
    for (final mark in context.marks) {
      if (identical(context.viewManager.coordViewOfMark(mark), this)) {
        return mark;
      }
    }
    return null;
  }

  String? _scaleKeyOf(ScaleBinding? binding) {
    if (binding == null) return null;
    return context.scaleManager.keyOf(binding);
  }

  List<double> _evenSlots(int count) {
    if (count <= 1) {
      return const [0.0];
    }
    final full = coord.sweepAngle.isFull;
    return List.generate(count, (i) => full ? i / count : i / (count - 1));
  }

  RadarAxis? _radarAxisAt(int index) {
    if (index < 0 || index >= coord.axes.length) {
      return null;
    }
    return coord.axes[index];
  }

  AxisSpec _defaultRadiusAxis(RadarRadiusAxisView axis) {
    final scale = axis.axisScale;
    final showValueAxis = axis.radarAxisIndex == 0;
    return AxisSpec.ofY(
      enable: true,
      scaleId: axis.encoder.scaleId,
      line: null,
      label: showValueAxis ? const AxisLabel(padding: 4) : null,
      tick: showValueAxis ? const AxisTick(inside: false) : null,
      splitLine: showValueAxis && (scale?.scaleType.isContinuous ?? false) ? const SplitLine() : null,
      splitArea: null,
      align: Align.center,
    );
  }

  List<AxisSpec> get _radiusAxisSpecs {
    if (coord.radiusAxisStyles.isNotEmpty) {
      return coord.radiusAxisStyles;
    }
    return coord.axisStyles.where((spec) => !spec.isX).toList(growable: false);
  }

  AngleAxisView? get _angleAxisView {
    for (final axis in _axisViews) {
      if (axis is RadarAngleAxisView) {
        return axis;
      }
    }
    return null;
  }
}
