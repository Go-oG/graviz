import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

final class AxisBuffer implements Disposable {
  final bool coordTransposed;
  final AxisDim axisDim;
  final AxisTickShape? Function(AxisTick axisTick, Scale scale, NormalizedRange range, AxisTickInfo tick) tickFun;
  final AxisLabelShape? Function(AxisLabel axisLabel, Scale scale, NormalizedRange range, AxisLabelInfo label) labelFun;
  final AxisLabelPlacer? placeLabel;
  final AxisShowData Function(Scale scale, NormalizedRange range, ScaleSpec? scaleSpec, AxisSpec? axisSpec)
  calculateFun;
  final VoidCallback repaint;

  AxisBuffer({
    required this.coordTransposed,
    required this.axisDim,
    required this.tickFun,
    required this.labelFun,
    this.placeLabel,
    required this.calculateFun,
    required this.repaint,
  });

  AxisShowData _result = const AxisShowData(
    scaleType: ScaleType.linear,
    visibleRange: NormalizedRange.zero,
    queryRange: NormalizedRange.zero,
    ticks: [],
    labels: [],
    bands: [],
    splitLines: [],
    splitAreas: [],
  );

  AxisShowData get result => _result;

  /// 存放当前用于绘制的 tick 缓冲区;动画过程中会包含 enter/update/remove 的全集
  List<AxisTickShape> tickBuffers = [];

  /// 存放当前用于绘制的 label 缓冲区; 动画过程中会包含 enter/update/remove 的全集
  List<AxisLabelShape> labelBuffers = [];

  bool _repaintQueued = false;
  bool _disposed = false;
  Set<int>? _autoVisibleTickIndexes;
  DiffShapes<AxisTickShape, Object, AxisTickFrame>? _activeTickDiff;
  DiffShapes<AxisLabelShape, Object, AxisLabelFrame>? _activeLabelDiff;
  List<AxisTickShape> _liveTickBuffers = [];
  List<AxisLabelShape> _liveLabelBuffers = [];

  void clearShape() {
    _activeTickDiff?.cancel();
    _activeTickDiff = null;
    _activeLabelDiff?.cancel();
    _activeLabelDiff = null;
    _autoVisibleTickIndexes = null;
    _disposeAll(tickBuffers, _liveTickBuffers);
    tickBuffers = [];
    _liveTickBuffers = [];

    _disposeAll(labelBuffers, _liveLabelBuffers);
    labelBuffers = [];
    _liveLabelBuffers = [];
  }

  List<AnimNode> update(
    AxisSpec? axisSpec,
    NormalizedRange range,
    Scale scale,
    ScaleSpec? scaleSpec, {
    required bool animate,
  }) {
    _result = calculateFun(scale, range, scaleSpec, axisSpec);
    final labelAnimations = updateLabels(axisSpec, scale, animate: animate);
    final tickAnimations = updateTicks(axisSpec, scale, animate: animate);
    return [...tickAnimations, ...labelAnimations];
  }

  List<AnimNode> updateTicks(AxisSpec? axisSpec, Scale scale, {required bool animate}) {
    _activeTickDiff?.cancel();
    _activeTickDiff = null;
    final allOldBuffers = tickBuffers;
    final oldBuffers = _liveTickBuffers;
    final axisTick = axisSpec?.tick;
    if (axisTick == null) {
      tickBuffers = [];
      _liveTickBuffers = [];
      _disposeAll(allOldBuffers, oldBuffers);
      return const [];
    }

    final animation = axisSpec?.animation;
    final shouldAnimate = animate && animation != null;
    final startFrames = shouldAnimate
        ? (Map<AxisTickShape, AxisTickFrame>.identity()..addEntries(oldBuffers.map((s) => MapEntry(s, s.pickSnap()))))
        : null;
    final newBuffers = _buildTicks(axisTick, scale, {for (final shape in oldBuffers) _tickKey(shape): shape});
    _liveTickBuffers = newBuffers;
    if (!shouldAnimate) {
      tickBuffers = newBuffers;
      final disposedShapes = Set<AxisTickShape>.identity();
      _disposeUnused(allOldBuffers, newBuffers, disposedShapes: disposedShapes);
      _disposeUnused(oldBuffers, newBuffers, disposedShapes: disposedShapes);
      return const [];
    }

    final disposedShapes = Set<AxisTickShape>.identity();
    // 立即释放上轮被中断的退场旧对象，避免作为本轮有效刻度再次退场
    _disposeUnused(allOldBuffers, oldBuffers, disposedShapes: disposedShapes);
    final diff = DiffShapes<AxisTickShape, Object, AxisTickFrame>(
      oldDataFun: () => oldBuffers,
      newDataFun: () => newBuffers,
      keyFun: _tickKey,
      startValueFun: (s, type) {
        final snap = startFrames?[s] ?? s.pickSnap();
        if (type == DiffType.add) {
          return snap.copyWith(alpha: 0);
        }
        return snap;
      },
      endValueFun: (s, type) {
        final snap = s.pickSnap();
        if (type == DiffType.remove) {
          return snap.copyWith(alpha: 0);
        }
        return snap;
      },
      applyFun: AxisTickFrame.lerp,
      animation: animation,
      onOnceFrameUpdate: (t, type, s1, s2) => _requestRepaint(),
      onAnimateStart: (sl) => tickBuffers = sl,
      onAnimateEnd: (sl) {
        tickBuffers = sl;
        _disposeUnused(oldBuffers, sl, disposedShapes: disposedShapes);
      },
    );
    _activeTickDiff = diff;
    final nodes = diff.layout(coordTransposed);
    if (nodes.isNotEmpty) {
      tickBuffers = List<AxisTickShape>.from(diff.activeShapes);
      // 起点已保存为快照，提前释放被新对象替代的旧对象，避免动画中断时遗留资源
      _disposeUnused(oldBuffers, tickBuffers, disposedShapes: disposedShapes);
    } else {
      _activeTickDiff = null;
    }
    return nodes;
  }

  List<AnimNode> updateLabels(AxisSpec? axisSpec, Scale scale, {required bool animate}) {
    _activeLabelDiff?.cancel();
    _activeLabelDiff = null;
    final allOldBuffers = labelBuffers;
    final oldBuffers = _liveLabelBuffers;
    final axisLabel = axisSpec?.label;
    if (axisLabel == null) {
      _autoVisibleTickIndexes = null;
      labelBuffers = [];
      _liveLabelBuffers = [];
      _disposeAll(allOldBuffers, oldBuffers);
      return const [];
    }
    final animation = axisSpec?.animation;
    final shouldAnimate = animate && animation != null;
    final startFrames = shouldAnimate
        ? (Map<AxisLabelShape, AxisLabelFrame>.identity()..addEntries(oldBuffers.map((s) => MapEntry(s, s.pickSnap()))))
        : null;
    final newBuffers = _buildLabels(
      axisLabel,
      scale,
      {for (final shape in oldBuffers) shape.diffKey: shape},
      autoHide: _shouldAutoHide(axisSpec),
    );
    _liveLabelBuffers = newBuffers;
    if (!shouldAnimate) {
      labelBuffers = newBuffers;
      final disposedShapes = Set<AxisLabelShape>.identity();
      _disposeUnused(allOldBuffers, newBuffers, disposedShapes: disposedShapes);
      _disposeUnused(oldBuffers, newBuffers, disposedShapes: disposedShapes);
      return const [];
    }

    final disposedShapes = Set<AxisLabelShape>.identity();
    _disposeUnused(allOldBuffers, oldBuffers, disposedShapes: disposedShapes);
    final diff = DiffShapes<AxisLabelShape, Object, AxisLabelFrame>(
      oldDataFun: () => oldBuffers,
      newDataFun: () => newBuffers,
      keyFun: (s) => s.diffKey,
      startValueFun: (s, type) {
        final snap = startFrames?[s] ?? s.pickSnap();
        if (type == DiffType.add) {
          return snap.copyWith(alpha: 0);
        }
        return snap;
      },
      endValueFun: (s, type) {
        final snap = s.pickSnap();
        if (type == DiffType.remove) {
          return snap.copyWith(alpha: 0);
        }
        return snap;
      },
      applyFun: AxisLabelFrame.lerp,
      animation: animation,
      onOnceFrameUpdate: (t, type, s1, s2) => _requestRepaint(),
      onAnimateStart: (sl) => labelBuffers = sl,
      onAnimateEnd: (sl) {
        labelBuffers = sl;
        _disposeUnused(oldBuffers, sl, disposedShapes: disposedShapes);
      },
    );
    _activeLabelDiff = diff;
    final nodes = diff.layout(coordTransposed);
    if (nodes.isNotEmpty) {
      labelBuffers = List<AxisLabelShape>.from(diff.activeShapes);
      _disposeUnused(oldBuffers, labelBuffers, disposedShapes: disposedShapes);
    } else {
      _activeLabelDiff = null;
    }
    return nodes;
  }

  Object _tickKey(AxisTickShape shape) => Pair(
    shape.tickInfo.value,
    shape.tickInfo.value == null ? shape.tickInfo.tick.index : null,
  );

  List<AxisTickShape> _buildTicks(AxisTick axisTick, Scale scale, Map<Object, AxisTickShape> reusable) {
    final ticks = result.ticks;
    final range = result.visibleRange;
    final drawList = <AxisTickShape>[];
    final interval = axisTick.tick.interval;
    final autoVisibleIndexes = _autoVisibleTickIndexes;
    for (final tick in ticks) {
      if (!_intervalVisible(tick.tick.index, interval)) {
        continue;
      }
      if (autoVisibleIndexes != null && !autoVisibleIndexes.contains(tick.tick.index)) {
        continue;
      }
      final sp = tickFun(axisTick, scale, range, tick);
      if (sp == null) {
        continue;
      }
      final key = _tickKey(sp);
      final previous = reusable[key];
      if (previous != null && previous.canReuse(sp)) {
        reusable.remove(key);
        previous.reuse(sp);
        if (!identical(previous, sp)) sp.dispose();
        drawList.add(previous);
      } else {
        drawList.add(sp);
      }
    }
    return drawList;
  }

  List<AxisLabelShape> _buildLabels(
    AxisLabel axisLabel,
    Scale scale,
    Map<Object, AxisLabelShape> reusable, {
    required bool autoHide,
  }) {
    final range = result.visibleRange;
    final labels = autoHide
        ? (result.labels.toList()..sort((a, b) {
            final position = a.scaleData.pos.value.compareTo(b.scaleData.pos.value);
            return position != 0 ? position : a.scaleData.index.compareTo(b.scaleData.index);
          }))
        : result.labels;
    final ends = axisLabel.showMinLabel == null && axisLabel.showMaxLabel == null
        ? (minLabel: null, maxLabel: null)
        : _labelEnds(labels);
    final candidates =
        <
          ({
            AxisLabelInfo label,
            AxisLabelShape shape,
            AxisLabelPlacement? reusedPlacement,
            bool forceVisible,
          })
        >[];
    final placer = placeLabel;
    final reservedShapes = placer == null ? null : Set<AxisLabelShape>.identity();

    for (final label in labels) {
      final isMinLabel = identical(label, ends.minLabel);
      final isMaxLabel = identical(label, ends.maxLabel);
      if ((isMinLabel && axisLabel.showMinLabel == false) || (isMaxLabel && axisLabel.showMaxLabel == false)) {
        continue;
      }
      final forceVisible =
          (isMinLabel && axisLabel.showMinLabel == true) || (isMaxLabel && axisLabel.showMaxLabel == true);
      if (!forceVisible && !_intervalVisible(label.scaleData.index, axisLabel.interval)) {
        continue;
      }
      if (placer == null) {
        final shape = labelFun(axisLabel, scale, range, label);
        if (shape != null) {
          candidates.add((label: label, shape: shape, reusedPlacement: null, forceVisible: forceVisible));
        }
        continue;
      }
      final placement = placer(axisLabel, scale, range, label);
      if (placement == null) continue;
      final previous = reusable[Pair(label.value, label.label)];
      final reuse = previous != null && previous.canReusePlacement(label, placement) && reservedShapes!.add(previous);
      candidates.add((
        label: label,
        shape: reuse ? previous : AxisLabelShape.at(label, placement),
        reusedPlacement: reuse ? placement : null,
        forceVisible: forceVisible,
      ));
    }

    Set<int>? selectedIndexes;
    if ((autoHide || axisLabel.hideOverLap) && candidates.length > 1) {
      final weightedBounds = <({Rect bounds, int weight})>[];
      for (final (index, candidate) in candidates.indexed) {
        final autoEndpoint = autoHide && (index == 0 || index == candidates.length - 1);
        // 显式启用的端点优先于任意数量的普通标签，自动模式的端点只增加一个权重。
        final weight = candidate.forceVisible ? candidates.length + 1 : (autoEndpoint ? 2 : 1);
        final placement = candidate.reusedPlacement;
        final bounds = placement == null
            ? _labelBounds(candidate.shape, reusable[candidate.shape.diffKey])
            : _rotateLabelBounds(
                candidate.shape.boundaryAt(placement.position, placement.align),
                placement.style.rotate,
              );
        weightedBounds.add((bounds: bounds, weight: weight));
      }
      selectedIndexes = AxisHelper.selectLabelIndexes(weightedBounds, axisDim);
    }

    final visibleTickIndexes = autoHide && candidates.isNotEmpty ? <int>{} : null;
    final drawList = <AxisLabelShape>[];
    for (final (index, candidate) in candidates.indexed) {
      final shape = candidate.shape;
      final previous = reusable[shape.diffKey];
      final placement = candidate.reusedPlacement;
      if (selectedIndexes != null && !selectedIndexes.contains(index)) {
        if (placement == null && !identical(previous, shape)) {
          shape.dispose();
        }
        continue;
      }

      visibleTickIndexes?.add(candidate.label.scaleData.index);
      if (placement != null) {
        reusable.remove(shape.diffKey);
        shape.reusePlacement(candidate.label, placement);
        drawList.add(shape);
      } else if (previous != null && previous.canReuse(shape)) {
        reusable.remove(shape.diffKey);
        previous.reuse(shape);
        if (!identical(previous, shape)) {
          shape.dispose();
        }
        drawList.add(previous);
      } else {
        drawList.add(shape);
      }
    }
    _autoVisibleTickIndexes = visibleTickIndexes;
    return drawList;
  }

  bool _shouldAutoHide(AxisSpec? axisSpec) {
    final axisLabel = axisSpec?.label;
    final tickInterval = axisSpec?.tick?.tick.interval ?? -1;
    return axisLabel != null &&
        axisLabel.interval < 0 &&
        tickInterval < 0 &&
        !axisLabel.hideOverLap &&
        axisLabel.showMinLabel == null &&
        axisLabel.showMaxLabel == null;
  }

  bool _intervalVisible(int index, int interval) {
    if (interval <= 0) {
      return true;
    }
    return index % (interval + 1) == 0;
  }

  ({AxisLabelInfo? minLabel, AxisLabelInfo? maxLabel}) _labelEnds(List<AxisLabelInfo> labels) {
    AxisLabelInfo? minLabel;
    AxisLabelInfo? maxLabel;
    for (final label in labels) {
      final pos = label.scaleData.pos.value;
      if (minLabel == null || pos < minLabel.scaleData.pos.value) {
        minLabel = label;
      }
      if (maxLabel == null || pos >= maxLabel.scaleData.pos.value) {
        maxLabel = label;
      }
    }
    return (minLabel: minLabel, maxLabel: maxLabel);
  }

  Rect _labelBounds(AxisLabelShape label, AxisLabelShape? previous) {
    final rect = previous != null && previous.canReuse(label) ? previous.targetBoundary(label) : label.boundary;
    return _rotateLabelBounds(rect, label.labelStyle.rotate);
  }

  Rect _rotateLabelBounds(Rect rect, Angle rotate) {
    if (rect.isEmpty || rotate.isZero) {
      return rect;
    }

    final sinValue = rotate.sin.abs();
    final cosValue = rotate.cos.abs();
    return Rect.fromCenter(
      center: rect.center,
      width: rect.width * cosValue + rect.height * sinValue,
      height: rect.width * sinValue + rect.height * cosValue,
    );
  }

  void _requestRepaint() {
    if (_disposed || _repaintQueued) return;
    _repaintQueued = true;
    // 同一调度帧中的多个动画分组统一通知，微任务在绘制前执行
    scheduleMicrotask(() {
      _repaintQueued = false;
      if (!_disposed) repaint();
    });
  }

  void _disposeUnused<T extends Disposable>(List<T> oldList, List<T> newList, {Set<T>? disposedShapes}) {
    final newSet = Set<T>.identity()..addAll(newList);
    for (final shape in oldList) {
      if (!newSet.contains(shape) && (disposedShapes == null || disposedShapes.add(shape))) {
        shape.dispose();
      }
    }
  }

  void _disposeAll<T extends Disposable>(List<T> first, List<T> second) {
    final disposed = Set<T>.identity();
    for (final shape in first) {
      if (disposed.add(shape)) {
        shape.dispose();
      }
    }
    for (final shape in second) {
      if (disposed.add(shape)) {
        shape.dispose();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    clearShape();
  }
}

final class AxisTickFrame {
  final Offset start;
  final Offset end;
  final List<Pair<Offset, Offset>>? micro;
  final double alpha;

  const AxisTickFrame({required this.start, required this.end, required this.micro, required this.alpha});

  static void lerp(AxisTickShape shape, AxisTickFrame begin, AxisTickFrame end, double t) {
    final startPos = begin.start == end.start ? begin.start : Offset.lerp(begin.start, end.start, t)!;
    final endPos = begin.end == end.end ? begin.end : Offset.lerp(begin.end, end.end, t)!;
    final microTick = _lerpMicroTick(shape, begin.micro, end.micro, t);
    final alpha = lerpDouble(begin.alpha, end.alpha, t)!;
    shape.start = startPos;
    shape.end = endPos;
    shape.microTick = microTick;
    shape.alpha = alpha;
  }

  static List<Pair<Offset, Offset>>? _lerpMicroTick(
    AxisTickShape shape,
    List<Pair<Offset, Offset>>? from,
    List<Pair<Offset, Offset>>? to,
    double t,
  ) {
    if (from == null && to == null) {
      return null;
    }
    if (identical(from, to)) return from;
    final fromList = from ?? const <Pair<Offset, Offset>>[];
    final toList = to ?? const <Pair<Offset, Offset>>[];
    final len = fromList.length > toList.length ? fromList.length : toList.length;
    if (len == 0) {
      return const [];
    }
    final result = shape.microTickBuffer(len);
    for (var i = 0; i < len; i++) {
      final fromPair = i < fromList.length ? fromList[i] : fromList.lastOrNull ?? toList[i];
      final toPair = i < toList.length ? toList[i] : toList.lastOrNull ?? fromList[i];
      if (t == 0 || fromPair == toPair) {
        result[i] = fromPair;
      } else if (t == 1) {
        result[i] = toPair;
      } else {
        result[i] = Pair(
          fromPair.first == toPair.first ? fromPair.first : Offset.lerp(fromPair.first, toPair.first, t)!,
          fromPair.second == toPair.second ? fromPair.second : Offset.lerp(fromPair.second, toPair.second, t)!,
        );
      }
    }
    return result;
  }

  AxisTickFrame copyWith({Offset? start, Offset? end, List<Pair<Offset, Offset>>? Function()? micro, double? alpha}) {
    return AxisTickFrame(
      start: start ?? this.start,
      end: end ?? this.end,
      micro: micro == null ? this.micro : micro(),
      alpha: alpha ?? this.alpha,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AxisTickFrame &&
            other.start == start &&
            other.end == end &&
            listsEqual(other.micro, micro) &&
            other.alpha == alpha;
  }

  @override
  int get hashCode => Object.hash(start, end, Object.hashAll(micro ?? const []), alpha);
}

final class AxisLabelFrame {
  final Offset pos;
  final double alpha;

  const AxisLabelFrame({required this.pos, required this.alpha});

  static void lerp(AxisLabelShape shape, AxisLabelFrame begin, AxisLabelFrame end, double t) {
    final pos = Offset.lerp(begin.pos, end.pos, t)!;
    final alpha = lerpDouble(begin.alpha, end.alpha, t)!;
    shape.setOpacity(alpha);
    shape.update(position: pos);
  }

  AxisLabelFrame copyWith({Offset? pos, double? alpha}) {
    return AxisLabelFrame(pos: pos ?? this.pos, alpha: alpha ?? this.alpha);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AxisLabelFrame && other.pos == pos && other.alpha == alpha;

  @override
  int get hashCode => Object.hash(pos, alpha);

  @override
  String toString() {
    return 'AxisLabelFrame { pos: $pos, alpha: $alpha }';
  }
}
