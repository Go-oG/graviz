import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

final class LegendManager implements Disposable {
  final Map<SeriesKey, LegendItem> _legendMap = {};
  late final UnmodifiableMapView<SeriesKey, LegendItem> _legendMapView = UnmodifiableMapView(_legendMap);
  ContinuousLegendItem? _continuousLegend;
  LegendType _resolvedType = LegendType.discrete;
  bool _hasSynced = false;
  final _skippedPositions = <Mark>{};

  UnmodifiableMapView<SeriesKey, LegendItem> get legendMap => _legendMapView;

  LegendItem? operator [](SeriesKey id) => _legendMap[id];

  Iterable<LegendItem> get legends => _legendMap.values;

  Iterable<LegendItem> get selectedLegends => _legendMap.values.where((e) => !e.disabled);

  Iterable<LegendItem> get unselectedLegends => _legendMap.values.where((e) => e.disabled);

  ContinuousLegendItem? get continuousLegend => _continuousLegend;

  LegendType get resolvedType => _resolvedType;

  @internal
  bool tracksDiscreteKeys(Mark mark) => !_skippedPositions.contains(mark);

  @internal
  bool positionScaleAffectsLegend(Context context, Mark mark) {
    final legend = context.option.legend;
    return legend?.preserveSelectionOnDataChange == false ||
        legend?.continuous.dim?.isPosDim == true ||
        legend?.valueFun != null ||
        tracksDiscreteKeys(mark) != _usesPositionLegend(context, mark);
  }

  /// 没有配置图例或图例交互时，连续坐标值不代表离散系列。
  bool _usesPositionLegend(Context context, Mark mark) {
    final option = context.option;
    if (option.legend != null || option.interactions.any((i) => i is LegendFilter || i is LegendHighlight)) {
      return true;
    }
    return context.scaleOf(mark, Dim.x)?.scaleType.isContinuous != true ||
        context.scaleOf(mark, Dim.y)?.scaleType.isContinuous != true;
  }

  void syncLegends(Context context, Iterable<Mark> marks, Map<Mark, DataFrame> dataFrameMap) {
    final nextItems = _buildLegend(context: context, marks: marks, dataFrameMap: dataFrameMap);
    final nextContinuous = _buildContinuousLegend(context, marks);

    final oldKeys = _legendMap.keys.toList(growable: false);
    final nextMap = <SeriesKey, LegendItem>{};
    var discreteChanged = false;
    var index = 0;
    for (final next in nextItems) {
      final old = _legendMap[next.seriesKey];
      if (old != null) {
        if (context.option.legend?.preserveSelectionOnDataChange ?? true) {
          next.disabledObs.value = old.disabledObs.value;
        }
        if (_legendEquals(old, next)) {
          next.dispose();
          nextMap[next.seriesKey] = old;
          if (index >= oldKeys.length || oldKeys[index] != next.seriesKey) {
            discreteChanged = true;
          }
          index++;
          continue;
        }
        _safeDisposeItem(old);
      }
      discreteChanged = true;
      nextMap[next.seriesKey] = next;
      index++;
    }

    for (final entry in _legendMap.entries) {
      if (!nextMap.containsKey(entry.key)) {
        discreteChanged = true;
        _safeDisposeItem(entry.value);
      }
    }

    final nextResolvedType = _resolveType(context.option.legend, nextContinuous);
    final continuousChanged = !_continuousLegendEquals(_continuousLegend, nextContinuous);
    final typeChanged = _resolvedType != nextResolvedType;

    _legendMap
      ..clear()
      ..addAll(nextMap);
    _continuousLegend = nextContinuous;
    _resolvedType = nextResolvedType;
    final shouldDispatch = !_hasSynced || discreteChanged || continuousChanged || typeChanged;
    _hasSynced = true;
    if (!shouldDispatch) {
      return;
    }
    final result = _legendMap.values.toList(growable: false);
    final snapshot = LegendSnapshot(discreteItems: result, continuousItem: nextContinuous, resolvedType: _resolvedType);
    context.dispatchAction(context, LegendAction(result: result, snapshot: snapshot));
  }

  List<LegendItem> _buildLegend({
    required Context context,
    required Iterable<Mark> marks,
    required Map<Mark, DataFrame> dataFrameMap,
  }) {
    final builderMap = <SeriesKey, _ItemBuilder>{};
    _skippedPositions.clear();

    for (final mark in marks) {
      final datumList = dataFrameMap[mark]?.legendDatums;
      if (datumList == null || datumList.isEmpty) {
        continue;
      }

      final positionOnly = DataFrame.isSimplePosition(context, mark);
      if (positionOnly && !_usesPositionLegend(context, mark)) {
        _skippedPositions.add(mark);
        continue;
      }
      final channels = context.encodeManager.channelSet(mark);
      final styleScale = channels?.get(Dim.style)?.scaleOf(context, mark);
      final shapeScale = channels?.get(Dim.shape)?.scaleOf(context, mark);
      final seenSeries = <SeriesKey>{};

      for (final datum in datumList) {
        // 已经填充的旧行可能带有 MaybeSeriesTransform 生成的样式对象，统一从原始编码取键。
        final seriesKey = datum.rawSeriesKey();
        if (_isDirectStyleValue(seriesKey.value)) {
          continue;
        }
        if (!seenSeries.add(seriesKey)) {
          continue;
        }
        final itemBuilder = builderMap.putIfAbsent(seriesKey, () => _ItemBuilder(seriesKey: seriesKey));
        itemBuilder.effectMarks.add(mark);

        if (styleScale != null) {
          final value = datum.rowDimData(Dim.style) ?? seriesKey.value;
          itemBuilder.tryMergeStyle(_resolvePaintStyle(styleScale, value));
        }
        if (shapeScale != null) {
          final value = datum.rowDimData(Dim.shape) ?? seriesKey.value;
          itemBuilder.tryMergeShapeType(_resolveShapeType(shapeScale, value), mark);
        }
      }
    }

    final result = <LegendItem>[];
    var index = 0;
    for (final builder in builderMap.values) {
      result.add(builder.build(context, context.option.legend, index));
      index++;
    }
    return result;
  }

  /// 直接样式值（PaintStyle/Color/Gradient）没有可读的分类名称，不参与图例构建
  bool _isDirectStyleValue(Object? value) => value is PaintStyle || value is Color || value is Gradient;

  ContinuousLegendItem? _buildContinuousLegend(Context context, Iterable<Mark> marks) {
    final legend = context.option.legend;
    final manual = legend?.continuous.range;
    if (manual != null && manual.isValid) {
      return ContinuousLegendItem(
        dim: legend?.continuous.dim,
        min: manual.min,
        max: manual.max,
        minLabel: _formatContinuousValue(legend, manual.min),
        maxLabel: _formatContinuousValue(legend, manual.max),
        gradient: manual.gradient,
      );
    }

    final configuredDim = legend?.continuous.dim;
    final candidate = configuredDim == null
        ? _firstContinuousChannel(context, marks, Dim.style)
        : _firstContinuousChannel(context, marks, configuredDim);
    if (candidate == null) {
      return null;
    }

    final domain = candidate.scale.domain;
    if (domain.length < 2) {
      return null;
    }
    final min = domain.first as Object;
    final max = domain.last as Object;
    final colors = _resolveContinuousColors(context, candidate.scale, min, max, legend?.continuous.sampleCount ?? 32);
    final direction = legend?.direction ?? AxisDir.horizontal;

    return ContinuousLegendItem(
      dim: candidate.dim,
      min: min,
      max: max,
      minLabel: _formatContinuousValue(legend, min),
      maxLabel: _formatContinuousValue(legend, max),
      gradient: LinearGradient(
        begin: direction == AxisDir.horizontal ? Alignment.centerLeft : Alignment.topCenter,
        end: direction == AxisDir.horizontal ? Alignment.centerRight : Alignment.bottomCenter,
        colors: colors,
        stops: List<double>.generate(colors.length, (index) => index / (colors.length - 1)),
      ),
    );
  }

  ({Dim dim, Scale scale})? _firstContinuousChannel(Context context, Iterable<Mark> marks, Dim dim) {
    for (final mark in marks) {
      final channels = context.encodeManager.channelSet(mark)?.channelList;
      if (channels == null) {
        continue;
      }
      for (final channel in channels) {
        if (channel.dim != dim) {
          continue;
        }
        final scale = context.scaleManager.get(mark, channel.encoder);
        if (scale != null && scale.scaleType.isContinuous) {
          return (dim: channel.dim, scale: scale);
        }
      }
    }
    return null;
  }

  List<Color> _resolveContinuousColors(Context context, Scale scale, Object min, Object max, int sampleCount) {
    final colors = <Color>[];
    if (min is num && max is num) {
      final distance = max - min;
      for (var index = 0; index < sampleCount; index++) {
        final value = min + distance * index / (sampleCount - 1);
        final mapped = _tryMapScale(scale, value);
        final color = switch (mapped) {
          Color value => value,
          PaintStyle value => value.pickColor,
          _ => null,
        };
        if (color != null) {
          colors.add(color);
        }
      }
    }
    if (colors.length >= 2) {
      return colors;
    }

    return Palette.schemeGnBu[9]!;
  }

  String _formatContinuousValue(Legend? legend, Object value) {
    return legend?.continuous.formatter?.call(value) ?? value.toString();
  }

  LegendType _resolveType(Legend? legend, ContinuousLegendItem? continuous) {
    return switch (legend?.type ?? LegendType.auto) {
      LegendType.discrete => LegendType.discrete,
      LegendType.continuous => LegendType.continuous,
      LegendType.auto => continuous == null ? LegendType.discrete : LegendType.continuous,
    };
  }

  PaintStyle? _resolvePaintStyle(Scale scale, Object value) {
    final mapped = _mapScaleValue(scale, value);

    if (mapped is PaintStyle) {
      return mapped;
    }
    if (mapped is Color) {
      return PaintStyle(fillColor: mapped, strokeColor: mapped);
    }

    return null;
  }

  ShapeSpec? _resolveShapeType(Scale scale, Object value) {
    final mapped = _mapScaleValue(scale, value);

    if (mapped is ShapeSpec) {
      return mapped;
    }
    if (mapped is ShapeKey) {
      return mapped.type;
    }

    return null;
  }

  Object? _mapScaleValue(Scale scale, Object value) {
    final mapped = _tryMapScale(scale, Channel.scaleValue(value, scale));
    if (mapped != null || scale.domain.isEmpty) return mapped;
    return _tryMapScale(scale, scale.domain.first);
  }

  dynamic _tryMapScale(Scale scale, dynamic value) {
    try {
      return scale.map(value);
    } catch (e) {
      return null;
    }
  }

  bool _legendEquals(LegendItem a, LegendItem b) {
    if (!identical(a, b)) {
      if (a.seriesKey != b.seriesKey || a.seriesKey.dim != b.seriesKey.dim) return false;
      if (a.disabled != b.disabled) return false;
      if (a.displayName != b.displayName) return false;
      if (a.value != b.value) return false;
      if (a.displayValue != b.displayValue) return false;
      if (a.shape != b.shape) return false;
      if (!identical(a.shapeMark, b.shapeMark)) return false;
      if (!_paintStyleEquals(a.style, b.style)) return false;
      if (a.effectMarks.length != b.effectMarks.length) return false;
      if (!a.effectMarks.containsAll(b.effectMarks)) return false;
    }
    return true;
  }

  bool _continuousLegendEquals(ContinuousLegendItem? a, ContinuousLegendItem? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.dim == b.dim &&
        a.min == b.min &&
        a.max == b.max &&
        a.minLabel == b.minLabel &&
        a.maxLabel == b.maxLabel &&
        a.gradient == b.gradient;
  }

  bool _paintStyleEquals(PaintStyle a, PaintStyle b) {
    return a.strokeColor == b.strokeColor &&
        a.strokeWidth == b.strokeWidth &&
        a.strokeGradient == b.strokeGradient &&
        a.strokeCap == b.strokeCap &&
        a.strokeJoin == b.strokeJoin &&
        a.fillColor == b.fillColor &&
        a.fillGradient == b.fillGradient &&
        listEquals(a.shadow, b.shadow);
  }

  @override
  void dispose() {
    for (final item in _legendMap.values) {
      _safeDisposeItem(item);
    }
    _legendMap.clear();
    _skippedPositions.clear();
    _continuousLegend = null;
  }

  static void _safeDisposeItem(LegendItem item) {
    if (!item.hasListeners) {
      item.dispose();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      item.dispose();
    });
  }
}

final class _ItemBuilder {
  final SeriesKey seriesKey;
  final effectMarks = <Mark>{};

  PaintStyle? _style;
  ShapeSpec? _shapeType;
  Mark? _shapeMark;

  _ItemBuilder({required this.seriesKey});

  void tryMergeStyle(PaintStyle? style) {
    if (style == null) return;
    _style ??= style;
  }

  void tryMergeShapeType(ShapeSpec? shapeType, Mark mark) {
    if (shapeType == null || _shapeType != null) return;
    _shapeType = shapeType;
    _shapeMark = mark;
  }

  LegendItem build(Context context, Legend? legend, int index) {
    final value = legend?.valueFun?.call(seriesKey);
    final displayValue = value == null ? null : legend?.valueFormatter?.call(value) ?? value.toString();
    final theme = context.option.theme;
    final color = theme.getSeriesColor(index);
    final shapeTypes = theme.shapeTypes;
    return LegendItem(
      seriesKey: seriesKey,
      effectMarks: effectMarks,
      shapeMark: _shapeMark ?? effectMarks.firstOrNull,
      displayName: legend?.formatter?.call(seriesKey.value) ?? seriesKey.value.toString(),
      shape: _shapeType ?? (shapeTypes.isEmpty ? ShapeSpec.circle : shapeTypes[index % shapeTypes.length]),
      style: _style ?? PaintStyle(strokeColor: color, fillColor: color),
      value: value,
      displayValue: displayValue,
    );
  }
}

final class ContinuousLegendItem {
  final Dim? dim;
  final Object min;
  final Object max;
  final String minLabel;
  final String maxLabel;
  final Gradient gradient;

  const ContinuousLegendItem({
    required this.dim,
    required this.min,
    required this.max,
    required this.minLabel,
    required this.maxLabel,
    required this.gradient,
  });
}

final class LegendSnapshot {
  final List<LegendItem> discreteItems;
  final ContinuousLegendItem? continuousItem;
  final LegendType resolvedType;

  const LegendSnapshot({required this.discreteItems, required this.continuousItem, required this.resolvedType});
}

final class _LegendBoolNotifier extends ValueNotifier<bool> {
  _LegendBoolNotifier(super.value);

  bool get isObserved => hasListeners;
}

final class LegendItem implements Disposable {
  final _LegendBoolNotifier _disabledObs = _LegendBoolNotifier(false);
  ValueNotifier<bool> get disabledObs => _disabledObs;
  bool _disposed = false;
  final SeriesKey seriesKey;
  final String displayName;
  final Set<Mark> effectMarks;
  final ShapeSpec shape;
  final Mark? shapeMark;
  final PaintStyle style;
  final Object? value;
  final String? displayValue;

  LegendItem({
    required this.seriesKey,
    required this.displayName,
    required this.effectMarks,
    required this.shape,
    this.shapeMark,
    required this.style,
    this.value,
    this.displayValue,
  });

  bool get disabled => _disabledObs.value;

  bool get hasListeners => !_disposed && _disabledObs.isObserved;

  void setDisabled(bool value) {
    if (_disposed || _disabledObs.value == value) return;
    _disabledObs.value = value;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _disabledObs.dispose();
  }

  @override
  String toString() {
    return "displayName:$displayName seriesKey:$seriesKey";
  }
}
