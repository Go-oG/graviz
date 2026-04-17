import 'package:flutter/animation.dart';
import 'package:graviz/graviz.dart' hide Curve;

///基准数据
final class Datum extends BasicData {
  static const _xList = "pos_X_list";
  static const _yList = "pos_Y_list";
  static final _illegalKeys = Set.unmodifiable({
    BasicData.keyOf(Dim.x),
    BasicData.keyOf(Dim.x0),
    BasicData.keyOf(Dim.x1),
    BasicData.keyOf(Dim.y),
    BasicData.keyOf(Dim.y0),
    BasicData.keyOf(Dim.y1),
  });

  final String id;
  final Mark mark;
  final int markIndex;
  final DataRow rowData;
  final int index;

  Datum(this.id, {required this.mark, required this.markIndex, required this.rowData, required this.index});

  @override
  String toString() {
    String s = super.toString();
    return "Mark:id=$id,markIndex:$markIndex,index=$index\n$s";
  }

  Object? get origin => rowData.rawData.firstOrNull;

  Object? rowDimData(Object? dim) {
    if (dim == null) {
      return null;
    }
    return rowData[dim];
  }

  List<DatumPosition> get xList => getAs<List<DatumPosition>>(_xList) ?? const [];

  set xList(List<DatumPosition>? value) => set(_xList, value);

  List<DatumPosition> get yList => getAs<List<DatumPosition>>(_yList) ?? const [];

  set yList(List<DatumPosition>? value) => set(_yList, value);

  double? get width => getAs<double>(Dim.width);

  set width(num? value) => set(Dim.width, value?.toDouble());

  double? get height => getAs<double>(Dim.height);

  set height(num? value) => set(Dim.height, value?.toDouble());

  double? get minWidth => getAs<double>(Dim.minWidth);

  set minWidth(num? value) => set(Dim.minWidth, value?.toDouble());

  double? get minHeight => getAs<double>(Dim.minHeight);

  set minHeight(num? value) => set(Dim.minHeight, value?.toDouble());

  double? get maxWidth => getAs<double>(Dim.maxWidth);

  set maxWidth(num? value) => set(Dim.maxWidth, value?.toDouble());

  double? get maxHeight => getAs<double>(Dim.maxHeight);

  set maxHeight(num? value) => set(Dim.maxHeight, value?.toDouble());

  Size? get size {
    final w = width;
    final h = height;
    if (w == null || h == null) {
      return null;
    }
    return Size(w, h);
  }

  set size(Size? value) {
    if (value == null) {
      remove(Dim.width);
      remove(Dim.height);
      return;
    }

    width = value.width;
    height = value.height;
  }

  GroupKey? get groupKey => getAs<GroupKey>(Dim.group);

  set groupKey(GroupKey? value) => set(Dim.group, value);

  GroupKey? get group => groupKey;

  set group(GroupKey? value) => groupKey = value;

  SeriesKey? get series => getAs<SeriesKey>(Dim.series);

  set series(SeriesKey? value) => set(Dim.series, value);

  ShapeKey? get shape => getAs<ShapeKey>(Dim.shape);

  set shape(ShapeKey? value) => set(Dim.shape, value);

  PaintStyle? get style => getAs<PaintStyle>(Dim.style);

  set style(PaintStyle? value) => set(Dim.style, value);

  double? get opacity => getAs<double>(Dim.opacity);

  set opacity(double? value) => set(Dim.opacity, value);

  double? get rotate => getAs<double>(Dim.rotate);

  set rotate(double? value) => set(Dim.rotate, value);

  String? get animationKey => getAs<String>(Dim.animationKey) ?? rowDimData(Dim.animationKey)?.toString();

  set animationKey(String? value) => set(Dim.animationKey, value);

  AnimationTransform? get enterType => getAs<AnimationTransform>(Dim.enterType);

  set enterType(AnimationTransform? value) => set(Dim.enterType, value);

  Curve? get enterEasing => getAs<Curve>(Dim.enterEasing);

  set enterEasing(Curve? value) => set(Dim.enterEasing, value);

  Curve? get enterCurve => enterEasing;

  set enterCurve(Curve? value) => enterEasing = value;

  Duration? get enterDuration => getAs<Duration>(Dim.enterDuration);

  set enterDuration(Duration? value) => set(Dim.enterDuration, value);

  Duration? get enterDelay => getAs<Duration>(Dim.enterDelay);

  set enterDelay(Duration? value) => set(Dim.enterDelay, value);

  AnimationTransform? get updateType => getAs<AnimationTransform>(Dim.updateType);

  set updateType(AnimationTransform? value) => set(Dim.updateType, value);

  Curve? get updateEasing => getAs<Curve>(Dim.updateEasing);

  set updateEasing(Curve? value) => set(Dim.updateEasing, value);

  Curve? get updateCurve => updateEasing;

  set updateCurve(Curve? value) => updateEasing = value;

  Duration? get updateDuration => getAs<Duration>(Dim.updateDuration);

  set updateDuration(Duration? value) => set(Dim.updateDuration, value);

  Duration? get updateDelay => getAs<Duration>(Dim.updateDelay);

  set updateDelay(Duration? value) => set(Dim.updateDelay, value);

  AnimationTransform? get exitType => getAs<AnimationTransform>(Dim.exitType);

  set exitType(AnimationTransform? value) => set(Dim.exitType, value);

  Curve? get exitEasing => getAs<Curve>(Dim.exitEasing);

  set exitEasing(Curve? value) => set(Dim.exitEasing, value);

  Curve? get exitCurve => exitEasing;

  set exitCurve(Curve? value) => exitEasing = value;

  Duration? get exitDuration => getAs<Duration>(Dim.exitDuration);

  set exitDuration(Duration? value) => set(Dim.exitDuration, value);

  Duration? get exitDelay => getAs<Duration>(Dim.exitDelay);

  set exitDelay(Duration? value) => set(Dim.exitDelay, value);

  AnimationTransform? animTypeOf(DiffType type) {
    return switch (type) {
      DiffType.add => enterType,
      DiffType.update => updateType,
      DiffType.remove => exitType,
    };
  }

  Curve? animCurveOf(DiffType type) {
    return switch (type) {
      DiffType.add => enterCurve,
      DiffType.update => updateCurve,
      DiffType.remove => exitCurve,
    };
  }

  Duration? animDurationOf(DiffType type) {
    return switch (type) {
      DiffType.add => enterDuration,
      DiffType.update => updateDuration,
      DiffType.remove => exitDuration,
    };
  }

  Duration? animDelayOf(DiffType type) {
    return switch (type) {
      DiffType.add => enterDelay,
      DiffType.update => updateDelay,
      DiffType.remove => exitDelay,
    };
  }

  AnimData? animSpecOf(AnimationSpec? config, DiffType type) {
    final localTransform = animTypeOf(type);
    final localDuration = animDurationOf(type);
    final localDelay = animDelayOf(type);
    final localCurve = animCurveOf(type);

    final hasLocalConfig = localTransform != null || localDuration != null || localDelay != null || localCurve != null;
    final configSpec = config?.specOf(type);

    if (!hasLocalConfig && configSpec == null) {
      return null;
    }

    return AnimData(
      animation: localTransform ?? configSpec?.animation ?? _defaultTransformOf(type),
      duration: localDuration ?? configSpec?.duration ?? _defaultDurationOf(type),
      delay: localDelay ?? configSpec?.delay ?? Duration.zero,
      curve: localCurve ?? configSpec?.curve ?? Curves.linear,
      threshold: _maxAnimationCountOf(configSpec),
    );
  }

  AnimationTransform _defaultTransformOf(DiffType type) {
    return switch (type) {
      DiffType.add => const FadeInAnimation(),
      DiffType.update => const MorphAnimation(),
      DiffType.remove => const FadeOutAnimation(),
    };
  }

  Duration _defaultDurationOf(DiffType type) {
    return switch (type) {
      DiffType.add => const Duration(milliseconds: 600),
      DiffType.update => const Duration(milliseconds: 300),
      DiffType.remove => const Duration(milliseconds: 400),
    };
  }

  int _maxAnimationCountOf(AnimData? spec) {
    return spec?.threshold ?? -1;
  }

  @override
  bool contentEquals(BasicData data) {
    if (data is! Datum) {
      return false;
    }
    if (identical(this, data)) {
      return true;
    }
    return id == data.id &&
        identical(mark, data.mark) &&
        markIndex == data.markIndex &&
        index == data.index &&
        rowData.contentEquals(data.rowData) &&
        super.contentEquals(data);
  }

  bool idEquals(Datum other) {
    return identical(this, other) || runtimeType == other.runtimeType && id == other.id;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || other is Datum && idEquals(other);
  }

  @override
  int get hashCode => id.hashCode;

  @override
  Set<String> illegalKey() => _illegalKeys;
}
