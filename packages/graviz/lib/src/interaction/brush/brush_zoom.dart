import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz/src/coord/window_zoom.dart';

/// 松开选框时将选中的绘图区放大到当前视图，保留原始数据和其他视图的范围
///
/// [BrushMode.x] 和 [BrushMode.y] 分别指屏幕水平、垂直方向，转置后含义不变
/// 可连续框选，调用 [reset] 恢复全图。选区按矩形裁剪，跨边界图形仅显示框内部分
///
/// ```dart
/// final zoom = BrushZoomInteraction();
/// final option = ChartOption(marks: [mark], interactions: [zoom]);
/// // 在重置按钮的回调中调用 zoom.reset()。
/// ```
class BrushZoomInteraction extends AbstractBrushInteraction {
  BrushZoomInteraction({
    super.brush = const Brush(supportMulti: false, selectedHandles: {}),
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.enable,
    super.priority,
    super.dragBehavior,
    super.events,
  });

  final ViewportStateStore _targets = ViewportStateStore();

  @override
  void didStartBrush(Context c, CoordView coord, Rect? rect) => coord.stopAllFling();

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) => _zoom(c, coord, rect);

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) => _zoom(c, coord, rect);

  void _zoom(Context c, CoordView view, Rect rect) {
    removeBrush(c: c, notifyEvent: false);
    if (!enable || view.isDisposed || !rect.isFinite) return;
    final plot = InteractionUtil.plotGlobalRect(view);
    final selection = rect.intersect(plot).shift(-plot.topLeft);
    if (selection.isEmpty ||
        (brush.mode != BrushMode.y && selection.width < brush.minSelectionSize) ||
        (brush.mode != BrushMode.x && selection.height < brush.minSelectionSize)) {
      return;
    }

    // 视口接收的是视觉轴范围，直接使用框在窗口中的位置，避免反转连续 Y 轴或重复转置。
    final zoomX = brush.mode != BrushMode.y && view.xViewPort.enableZoom;
    final zoomY = brush.mode != BrushMode.x && view.yViewPort.enableZoom;
    final target = Rect.fromLTRB(
      zoomX ? selection.left / plot.width : 0,
      zoomY ? selection.top / plot.height : 0,
      zoomX ? selection.right / plot.width : 1,
      zoomY ? selection.bottom / plot.height : 1,
    );
    if (target == const Rect.fromLTWH(0, 0, 1, 1)) return;
    _targets.pruneDisposed();
    _targets.touchView(view);
    view.stopAllFling();
    if (view is WindowZoom) {
      view.zoomWindow(target);
      return;
    }

    void zoomAxis(AxisDim dim, double start, double end) {
      final axis = view.viewportOf(dim);
      if (start == 0 && end == 1) return;
      final a = axis.normalizeOf(start * axis.viewSize);
      final b = axis.normalizeOf(end * axis.viewSize);
      if (b <= a || axis.near(a, b)) return;
      _targets.recordOnce(view, dim, axis);
      dispatchAction(
        CoordZoomToRangeAction(
          coord: view.coord,
          direction: dim,
          range: NormalizedRange.of(a, b),
          expandMaxZoom: true,
        ),
      );
    }

    view.viewport.batch(() {
      zoomAxis(AxisDim.x, target.left, target.right);
      zoomAxis(AxisDim.y, target.top, target.bottom);
    });
  }

  /// 重置本交互缩放过的视图。传入 [coord] 可仅重置指定坐标系。
  void reset({Coord? coord}) {
    final c = contextOrNull;
    if (c == null || c.isDisposed) return;
    if (coord == null || this.coord?.coord == coord) {
      removeBrush(c: c, notifyEvent: false);
    }
    for (final view in _targets.views.toList()) {
      if (coord != null && coord != view.coord) continue;
      final axes = _targets.removeView(view)!;
      if (view.isDisposed) continue;
      view.stopAllFling();
      if (view is WindowZoom) {
        view.resetWindow();
        continue;
      }
      view.viewport.batch(() {
        for (final entry in axes.entries) {
          final axis = view.viewportOf(entry.key);
          final state = entry.value;
          if (axis.isContentUnbounded) {
            // 无限画布没有全量范围，恢复首次框选前的相机位置
            axis.reset(zoom: state.zoom, scroll: state.scroll);
          } else {
            dispatchAction(
              CoordZoomToRangeAction(coord: view.coord, direction: entry.key, range: NormalizedRange.full),
            );
          }
          axis.setMaxZoom(state.maxZoom);
        }
      });
    }
  }

  @override
  void onDetach(Context context) {
    _targets.clear();
    super.onDetach(context);
  }
}
