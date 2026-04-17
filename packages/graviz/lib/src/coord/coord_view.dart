import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class CoordView<T extends Coord> extends CoordApi<T> with ScaleEventMixin, IndicatorMixin<T> {
  final Map<String, AxisView> axisViewMap = {};
  List<AxisView>? _axisViewListCache;

  late final _actionHandler = CoordActionHandler(this);

  CoordView(super.context, super.coord);

  Iterable<MarkView> get markViews => children.whereType<MarkView>();

  WorldCamera? get worldCamera => viewport is WorldCamera ? viewport as WorldCamera : null;

  /// 在内容坐标系中绘制
  void paintContent(Canvas2 canvas, VoidCallback painter) {
    if (contentScale == const Offset(1, 1) && contentTranslation == Offset.zero) {
      painter();
      return;
    }
    canvas.save();
    canvas.translate(contentTranslation.dx, contentTranslation.dy);
    canvas.scale(contentScale.dx, contentScale.dy);
    painter();
    canvas.restore();
  }

  Rect get contentClipRect {
    final rect = Offset.zero & windowBox.size;
    if (!hasUnboundedContent && xViewPort.scroll == 0 && yViewPort.scroll == 0) {
      return rect.inflate(20);
    }
    return rect;
  }

  Rect transformContentDirtyRect(Rect rect) => contentToViewRect(rect).intersect(contentClipRect);

  @override
  void onCreated() {
    addViewInner(BrushView(context), relayout: false);
    addDispose(viewport.listen(onViewportChanged, Priority.highest));
    _actionHandler.bind();
    syncAxisViews();
    super.onCreated();
  }

  @override
  void dispose() {
    axisViewMap.clear();
    _axisViewListCache = null;
    _actionHandler.dispose();
    super.dispose();
  }

  @protected
  void initAxisIfNeed() {
    final bindings = <String, ScaleBinding>{};
    for (var mark in context.marks) {
      if (!identical(context.viewManager.coordViewOfMark(mark), this)) {
        continue;
      }

      for (final encoder in mark.encoders.where((e) => e.dim == Dim.x || e.dim == Dim.y)) {
        final binding = ScaleBinding(mark: mark, encoder: encoder);
        final key = context.scaleManager.keyOf(binding);
        if (key != null) {
          bindings.putIfAbsent(key, () => binding);
        }
      }
    }
    for (final entry in axisViewMap.entries.toList()) {
      final binding = bindings[entry.key];
      if (binding != null && entry.value.scaleBinding == binding) {
        continue;
      }
      removeView(entry.value, relayout: false);
      entry.value.dispose();
      axisViewMap.remove(entry.key);
    }
    List<AxisView> viewList = [];
    for (final entry in bindings.entries) {
      final axisView = axisViewMap[entry.key];
      if (axisView != null) {
        viewList.add(axisView);
        continue;
      }
      final vv = onBuildAxisView(entry.value);
      viewList.add(vv);
      axisViewMap[entry.key] = vv;
      addViewInner(vv, relayout: false);
    }
    _axisViewListCache = null;
    assignDefaultAxisSpecs(viewList);
    onAllocateAxisIndex(viewList);
  }

  void syncAxisViews() {
    initAxisIfNeed();
  }

  @protected
  void assignDefaultAxisSpecs(List<AxisView> axes) {
    var xIndex = 0;
    var yIndex = 0;
    for (final axis in axes) {
      if (axis.hasScaleAxisSpec) continue;
      axis.setDefaultSpecIndex(axis.dataAxisDim.isX ? xIndex++ : yIndex++);
    }
  }

  @protected
  void onAllocateAxisIndex(List<AxisView> axisViewList) {
    Map<Dim, List<AxisView>> viewMap = {};
    for (var view in axisViewList) {
      viewMap.putIfAbsent(view.encoder.dim, () => []).add(view);
    }
    for (var list in viewMap.values) {
      int i = 0;
      for (var view in list) {
        view.axisIndex.index = i++;
        view.axisIndex.total = list.length;
      }
    }
  }

  @protected
  AxisView onBuildAxisView(ScaleBinding binding);

  @override
  void onScaleChanged(ScaleChangeEvent e) {
    final axisView = axisViewMap[e.scaleKey];
    if (axisView == null) {
      return;
    }
    onScalerChange(e);
    requestLayout(LayoutReason.coordZoom);
  }

  @protected
  void onScalerChange(ScaleChangeEvent e) {}

  @override
  bool markSelfDirtyLayout(LayoutReason reason) {
    // 布局中的视口尺寸变化已由当前布局处理，无需再次布局并中断动画
    if (reason == LayoutReason.coordZoom && mRState == RenderState.inLayout) return false;
    return super.markSelfDirtyLayout(reason);
  }

  @protected
  void onViewportChanged(CoordViewportEvent e) {
    if (viewportChangeNeedsLayout(e)) {
      requestLayout(LayoutReason.coordZoom);
      return;
    }
    repaint(dirty: [selfBox]);
  }

  int axisCount(Dim dim) {
    int c = 0;
    for (var axis in axisViewMap.values) {
      if (axis.encoder.dim == dim) {
        c++;
      }
    }
    return c;
  }

  AxisView axisView(ScaleBinding binding) {
    final scaleKey = context.scaleManager.keyOf(binding);
    final axisView = scaleKey == null ? null : axisViewMap[scaleKey];
    if (axisView != null) {
      return axisView;
    }
    for (final axis in axisViewMap.values) {
      if (axis.scaleBinding == binding) return axis;
    }
    throw StateError('AxisView not found for encoder($binding).');
  }

  @override
  List<AxisView> get axisViewList => _axisViewListCache ??= List.unmodifiable(axisViewMap.values);

  ///获取完整的绘制区域 包含了缩放倍数
  Boundary? get paintBoundary;

  @nonVirtual
  @override
  Priority get scaleListenerPriority => Priority.highest;
}
