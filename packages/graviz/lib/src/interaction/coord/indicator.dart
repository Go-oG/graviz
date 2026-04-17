import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Alignment;
import 'package:graviz/graviz.dart';

mixin IndicatorMixin<T extends Coord> on CoordApi<T> {
  List<AxisView> get axisViewList;

  late final _handler = ProxyActionHandler(
    call: (c, action) {
      if (action is CoordIndicatorAction) {
        if (handleIndicatorAction(action)) {
          return HandleResult.stopped;
        }
      }
      return HandleResult.continuance;
    },
    actionTypes: [CoordIndicatorAction],
  );

  _CoordIndicatorView? _view;
  Pair<ScaleBinding, ScaleBinding>? _curIndicatorAxisList;

  @override
  void onCreated() {
    _view = _CoordIndicatorView(context);
    addViewInner(_view!, relayout: false);
    addDispose(context.actionDispatcher.addHandler(_handler));
    super.onCreated();
  }

  @override
  void dispose() {
    _view = null;
    super.dispose();
  }

  bool handleIndicatorAction(CoordIndicatorAction action) {
    if (coord.type.isCustom) {
      return false;
    }
    if (!(identical(action.coord, coord) || action.coord == coord)) {
      return false;
    }

    final config = action.config;
    if (config == null || config.isEmpty) {
      _view?.setData(null);
    } else {
      _view?.setData(_resolveState(action, config));
    }
    return true;
  }

  IndicatorState? _resolveState(CoordIndicatorAction action, List<Indicator> config) {
    final position = action.position;
    if (position == null) {
      return null;
    }
    final previousAxisList = _curIndicatorAxisList;
    _curIndicatorAxisList = indicatorAxisPair;

    try {
      final coordLocal = globalToLocal(position, includeScroll: false);
      final items = <IndicatorItem>[];
      for (final itemConfig in config) {
        items.addAll(_resolveItems(action, itemConfig, coordLocal));
      }
      if (items.isEmpty) {
        return null;
      }
      return IndicatorState(config: config, items: items);
    } finally {
      _curIndicatorAxisList = previousAxisList;
    }
  }

  List<IndicatorItem> _resolveItems(CoordIndicatorAction action, Indicator config, Offset rawCoordLocal) {
    final content = windowBox;
    var coordLocal = rawCoordLocal;
    final isInside = content.contains(coordLocal);

    if (!isInside) {
      switch (config.overflow) {
        case IndicatorOverflow.hide:
          return const [];
        case IndicatorOverflow.clamp:
          coordLocal = Offset(
            coordLocal.dx.clamp(content.left, content.right),
            coordLocal.dy.clamp(content.top, content.bottom),
          );
          break;
        case IndicatorOverflow.allow:
          if (config.requireInsideCoord && config.triggerMode == IndicatorTriggerMode.autoHideOutside) {
            return const [];
          }
          break;
      }
    }

    final local = coordLocalToViewLocal(coordLocal);
    final rawNormalized = indicatorLocalToNormalized(local);
    if (rawNormalized == null) {
      return const [];
    }

    final snapped = snapIndicatorPosition(config, rawNormalized) ?? rawNormalized;
    final resolvedLocal = indicatorNormalizedToLocal(snapped);
    final buildContext = IndicatorContext(
      coord: this,
      action: action,
      config: config,
      rawLocal: local,
      resolvedLocal: resolvedLocal,
      rawNormalized: rawNormalized,
      resolvedNormalized: snapped,
      contentRect: indicatorVisibleRect,
    );

    final values = <IndicatorValue>[];
    var hasVisibleValue = false;
    for (final value in resolveIndicatorValues(buildContext)) {
      final visible = value.visible && value.kind == config.axisDim;
      hasVisibleValue |= visible;
      values.add(
        visible == value.visible ? value : IndicatorValue(kind: value.kind, value: value.value, visible: visible),
      );
    }
    if (!hasVisibleValue) {
      return const [];
    }
    return buildIndicatorItems(buildContext, values);
  }

  @protected
  Rect get indicatorVisibleRect {
    final view = _view;
    if (view != null && view.hasSize) {
      return view.selfBox;
    }
    return Rect.fromLTWH(0, 0, windowBox.width, windowBox.height);
  }

  @protected
  NormalizedOffset? indicatorLocalToNormalized(Offset local) {
    final pair = curIndicatorAxisPair;
    if (pair == null) {
      return null;
    }
    return normalizeOf(pair.first, local.dx, pair.second, local.dy, includeScroll: true);
  }

  @protected
  Offset indicatorNormalizedToLocal(NormalizedOffset normalized) {
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      final visual = visualPositionOfData(normalized);
      return Offset(xViewPort.pixelOf(visual.dx), yViewPort.pixelOf(visual.dy));
    }
    final content = pixelPosOf(axisList.first, normalized.dx, axisList.second, normalized.dy);
    return Offset(xViewPort.contentToView(content.dx), yViewPort.contentToView(content.dy));
  }

  @protected
  Pair<ScaleBinding, ScaleBinding>? get indicatorAxisPair {
    ScaleBinding? xBinding;
    ScaleBinding? yBinding;
    for (final view in axisViewList) {
      final binding = view.scaleBinding;
      if (binding.isXPos) {
        xBinding ??= binding;
      } else if (!binding.isXPos) {
        yBinding ??= binding;
      }
      if (xBinding != null && yBinding != null) {
        return Pair(xBinding, yBinding);
      }
    }

    if (xBinding == null && yBinding == null) {
      return null;
    }
    final mark = xBinding?.mark ?? yBinding!.mark;
    return Pair(
      xBinding ??
          ScaleBinding(
            mark: mark,
            encoder: const NoneEncoder(dim: Dim.x),
          ),
      yBinding ??
          ScaleBinding(
            mark: mark,
            encoder: const NoneEncoder(dim: Dim.y),
          ),
    );
  }

  @protected
  Pair<ScaleBinding, ScaleBinding>? get curIndicatorAxisPair => _curIndicatorAxisList ?? indicatorAxisPair;

  /// 通用层只负责得到“当前位置对应哪些维度值”
  /// 例如笛卡尔返回 [x, y]
  /// 极坐标返回 [radius, angle]
  @protected
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) {
    return [
      IndicatorValue(kind: AxisDim.x, value: ctx.resolvedNormalized.dx),
      IndicatorValue(kind: AxisDim.y, value: ctx.resolvedNormalized.dy),
    ];
  }

  /// 由具体 coord 决定如何把各维度值变成 shape/label
  @protected
  List<IndicatorItem> buildIndicatorItems(IndicatorContext ctx, List<IndicatorValue> values);

  @protected
  NormalizedOffset? snapIndicatorPosition(Indicator config, NormalizedOffset raw) {
    Normalized snapAxis(AxisDim kind, Normalized raw) {
      final label = _axisViewOf(kind)?.labelAt(raw);
      return label?.pos ?? raw;
    }

    return switch (config.snapMode) {
      SnapMode.none => raw,
      SnapMode.nearestX => NormalizedOffset(snapAxis(AxisDim.x, raw.dx), raw.dy),
      SnapMode.nearestY => NormalizedOffset(raw.dx, snapAxis(AxisDim.y, raw.dy)),
      SnapMode.nearestXY => NormalizedOffset(snapAxis(AxisDim.x, raw.dx), snapAxis(AxisDim.y, raw.dy)),
      SnapMode.nearestPoint => _snapNearestPoint(raw) ?? raw,
    };
  }

  NormalizedOffset? _snapNearestPoint(NormalizedOffset raw) {
    final local = indicatorNormalizedToLocal(raw);
    final global = localToGlobal(local + windowBox.topLeft, includeScroll: false);

    Offset? nearestGlobal;
    double nearestDistance = double.infinity;
    for (final child in children) {
      if (child is! MarkView || !child.isInteractive || !child.hasSize) continue;
      final hit = _nearestElementInView(child, global, nearestDistance);
      if (hit != null && hit.$2 < nearestDistance) {
        nearestGlobal = hit.$1;
        nearestDistance = hit.$2;
      }
    }

    if (nearestGlobal == null) {
      return null;
    }
    final coordLocal = globalToLocal(nearestGlobal, includeScroll: false);
    return indicatorLocalToNormalized(coordLocalToViewLocal(coordLocal));
  }

  (Offset, double)? _nearestElementInView(MarkView view, Offset global, double currentBestSq) {
    final count = view.elementStore.elementAllCount;
    if (count <= 0) {
      return null;
    }
    if (count > 64) {
      final localPoint = view.globalToLocal(global, includeScroll: true);
      final visible = view.visibleContentBox;
      final contentScale = view.coord.contentScale;
      final isotropic = (contentScale.dx - contentScale.dy).abs() <= 1e-6;
      if (isotropic && visible.width.isFinite && visible.height.isFinite) {
        final maxRadius = math.max(visible.width, visible.height);
        final scaleFactor = contentScale.dx.abs() > 1e-6 ? contentScale.dx.abs() : 1.0;
        var radius = math.min(maxRadius, 24.0 / scaleFactor);
        if (radius > 0) {
          while (radius <= maxRadius) {
            final candidates = view.elementStore.search(Rect.fromCircle(center: localPoint, radius: radius));
            Offset? bestLocalCenter;
            var bestLocalSq = double.infinity;
            for (final element in candidates) {
              if (element is! MarkElement || element.removed) {
                continue;
              }
              final center = element.boundary.boxCenter;
              final distSq = (center - localPoint).distanceSquared;
              if (distSq < bestLocalSq) {
                bestLocalSq = distSq;
                bestLocalCenter = center;
              }
            }
            // 元素包围盒必包含自身中心，各向同性下当最近中心距离 <= radius 时，圆外不可能存在更近元素
            if (bestLocalCenter != null && bestLocalSq <= radius * radius) {
              final bestGlobal = view.localToGlobal(bestLocalCenter, includeScroll: true);
              final globalSq = (bestGlobal - global).distanceSquared;
              return globalSq < currentBestSq ? (bestGlobal, globalSq) : null;
            }
            if (radius >= maxRadius) {
              break;
            }
            radius = math.min(maxRadius, radius * 4);
          }
        }
      }
    }

    Offset? nearestGlobal;
    var bestSq = currentBestSq;
    for (final element in view.getAllElements()) {
      if (element is! MarkElement || element.removed) {
        continue;
      }
      final center = view.localToGlobal(element.boundary.boxCenter, includeScroll: true);
      final distance = (center - global).distanceSquared;
      if (distance < bestSq) {
        bestSq = distance;
        nearestGlobal = center;
      }
    }
    return nearestGlobal == null ? null : (nearestGlobal, bestSq);
  }

  @protected
  String? formatIndicatorText(IndicatorValue value, IndicatorContext ctx) {
    final scaleLabel = lookupScaleLabel(value);
    if (scaleLabel != null) {
      final rawValue = scaleLabel.value;
      final axis = _axisViewOf(value.kind);
      if (axis != null) {
        return axis.formatLabel(rawValue);
      }
      return const ObjectFormatter().format(rawValue);
    }
    return value.value.value.toStringAsFixed(3);
  }

  @protected
  ScaleData? lookupScaleLabel(IndicatorValue value) => _axisViewOf(value.kind)?.labelAt(value.value);

  AxisView? _axisViewOf(AxisDim kind) {
    for (final axis in axisViewList) {
      final dim = axis.encoder.dim;
      if (kind == AxisDim.x && dim.isXPos) {
        return axis;
      }
      if (kind == AxisDim.y && dim.isYPos) {
        return axis;
      }
    }
    return null;
  }

  @nonVirtual
  Text2 buildIndicatorText(
    String text,
    Offset point,
    LabelStyle style, {
    IndicatorLabelAlign labelAlign = IndicatorLabelAlign.auto,
    Alignment autoAlign = Alignment.center,
    Text2? old,
  }) {
    final align = switch (labelAlign) {
      IndicatorLabelAlign.start => Alignment.centerLeft,
      IndicatorLabelAlign.center => Alignment.center,
      IndicatorLabelAlign.end => Alignment.centerRight,
      IndicatorLabelAlign.auto => autoAlign,
    };
    if (old != null && old.text == text) {
      old.update(style: style, position: point, align: align);
      return old;
    }
    return Text2(text: text, alignPoint: point, labelStyle: style, align: align);
  }
}

final class IndicatorContext {
  final CoordApi coord;
  final CoordIndicatorAction action;
  final Indicator config;

  final Offset rawLocal;
  final Offset resolvedLocal;

  final NormalizedOffset rawNormalized;

  final NormalizedOffset resolvedNormalized;

  final Rect contentRect;

  const IndicatorContext({
    required this.coord,
    required this.action,
    required this.config,
    required this.rawLocal,
    required this.resolvedLocal,
    required this.rawNormalized,
    required this.resolvedNormalized,
    required this.contentRect,
  });
}

final class IndicatorValue {
  final AxisDim kind;
  final Normalized value;
  final bool visible;

  const IndicatorValue({required this.kind, required this.value, this.visible = true});
}

final class IndicatorItem {
  final AxisDim kind;
  final bool visible;
  final List<StyledShape> shapes;
  final List<Text2> labels;

  const IndicatorItem({required this.kind, required this.visible, required this.shapes, required this.labels});
}

final class StyledShape {
  final Shape shape;
  final PaintStyle style;

  const StyledShape({required this.shape, required this.style});
}

final class IndicatorState {
  final List<Indicator> config;
  final List<IndicatorItem> items;
  final Rect? dirtyRect;

  IndicatorState({required this.config, required this.items}) : dirtyRect = _computeDirtyRect(items);

  static Rect? _computeDirtyRect(List<IndicatorItem> items) {
    List<Rect> rectList = [];
    for (final item in items) {
      if (!item.visible) {
        continue;
      }
      for (final styled in item.shapes) {
        rectList.add(styled.shape.boundary.asRect.inflate(styled.style.strokeWidth / 2));
      }
      for (final label in item.labels) {
        rectList.add(label.boundary);
      }
    }
    return BoundsUtil.rectsBounds(rectList);
  }
}

final class _CoordIndicatorView extends ViewNode {
  _CoordIndicatorView(super.context) {
    zIndex = Priority.highest - 1;
  }

  IndicatorState? _data;

  IndicatorState? get data => _data;

  void setData(IndicatorState? value) {
    if (identical(_data, value)) {
      return;
    }
    final oldData = _data;
    final oldDirty = oldData?.dirtyRect?.inflate(1);
    _data = value;
    _disposeState(oldData);
    _repaintDirty(oldDirty);
  }

  @override
  void dispose() {
    _disposeState(_data);
    _data = null;
    super.dispose();
  }

  void _disposeState(IndicatorState? state) {
    if (state == null) {
      return;
    }
    for (final item in state.items) {
      for (final styled in item.shapes) {
        styled.shape.dispose();
      }
      for (final label in item.labels) {
        label.dispose();
      }
    }
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {}

  @override
  void onDraw(Canvas2 canvas) {
    final data = _data;
    if (data == null) {
      return;
    }
    for (final item in data.items) {
      if (!item.visible) {
        continue;
      }
      for (final styled in item.shapes) {
        styled.shape.draw(canvas, null, styled.style);
      }
    }
    for (final item in data.items) {
      if (!item.visible) {
        continue;
      }
      for (final label in item.labels) {
        label.draw(canvas, null);
      }
    }
  }

  void _repaintDirty(Rect? oldDirty) {
    // 指示器标签可能绘制在坐标轴外侧，不可按 selfBox 裁切，否则移动/隐藏后会留下残影
    final nextDirty = _data?.dirtyRect?.inflate(1);
    final dirty = switch ((oldDirty, nextDirty)) {
      (final old?, final next?) when !old.isEmpty && !next.isEmpty => old.expandToInclude(next),
      (final old?, _) when !old.isEmpty => old,
      (_, final next?) when !next.isEmpty => next,
      _ => null,
    };
    if (dirty == null || dirty.isEmpty) {
      return;
    }
    repaint(dirty: [dirty]);
  }
}
