import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:quiver/check.dart';

final class CoordViewportEvent {
  final ViewportEvent? xEvent;
  final ViewportEvent? yEvent;

  const CoordViewportEvent({this.xEvent, this.yEvent});

  bool get hasX => xEvent != null;

  bool get hasY => yEvent != null;

  bool get needLayout => xEvent?.needLayout == true || yEvent?.needLayout == true;

  ViewportEvent? eventOf(AxisDim dim) => dim == AxisDim.x ? xEvent : yEvent;
}

class CoordViewport extends BroadcastObs<CoordViewportEvent> {
  final Viewport x;
  final Viewport y;

  late final ListenerSubscription<ViewportEvent> _xSubscription;
  late final ListenerSubscription<ViewportEvent> _ySubscription;

  bool _batching = false;
  bool _replayingAxisEvent = false;
  ViewportEvent? _pendingXEvent;
  ViewportEvent? _pendingYEvent;

  CoordViewport({required this.x, required this.y}) {
    _xSubscription = x.listen((event) {
      _onAxisChanged(AxisDim.x, event);
    }, Priority.highest);
    _ySubscription = y.listen((event) {
      _onAxisChanged(AxisDim.y, event);
    }, Priority.highest);
  }

  @override
  void dispose() {
    _xSubscription.dispose();
    _ySubscription.dispose();
    x.dispose();
    y.dispose();
    super.dispose();
  }

  T batch<T>(T Function() action) {
    if (_batching) {
      return action();
    }

    _batching = true;
    _pendingXEvent = null;
    _pendingYEvent = null;
    final xState = _ViewportState.snapshot(x);
    final yState = _ViewportState.snapshot(y);
    x.freeze();
    y.freeze();
    try {
      return action();
    } finally {
      x.unfreeze();
      y.unfreeze();
      _pendingXEvent = _eventDiff(xState, x);
      _pendingYEvent = _eventDiff(yState, y);
      _batching = false;
      _flushPending();
    }
  }

  void freeze() {
    x.freeze();
    y.freeze();
  }

  void unfreeze() {
    x.unfreeze();
    y.unfreeze();
  }

  void setViewSize(double width, double height) {
    batch(() {
      x.setViewSize(width);
      y.setViewSize(height);
    });
  }

  /// 将内容坐标转换为视口坐标
  Offset contentToView(Offset point) {
    return Offset(x.contentToView(point.dx), y.contentToView(point.dy));
  }

  /// 将视口坐标转换为内容坐标
  Offset viewToContent(Offset point) {
    return Offset(x.viewToContent(point.dx), y.viewToContent(point.dy));
  }

  /// 将内容区域转换为视口区域
  Rect contentToViewRect(Rect rect) {
    return Rect.fromPoints(contentToView(rect.topLeft), contentToView(rect.bottomRight));
  }

  /// 将视口区域转换为内容区域
  Rect viewToContentRect(Rect rect) {
    return Rect.fromPoints(viewToContent(rect.topLeft), viewToContent(rect.bottomRight));
  }

  /// 当前视口可见的内容区域
  Rect get visibleContentRect {
    return viewToContentRect(Offset.zero & contentViewSize);
  }

  /// 二维内容平面的视口尺寸
  Size get contentViewSize => Size(x.viewSize, y.viewSize);

  /// 内容坐标转换到视口坐标时使用的缩放比例
  Offset get contentScale => Offset(x.contentScale, y.contentScale);

  /// 内容坐标原点转换到视口后的偏移
  Offset get contentTranslation => contentToView(Offset.zero);

  bool get hasUnboundedContent => x.isContentUnbounded || y.isContentUnbounded;

  bool needsLayout(CoordViewportEvent event) {
    final xNeedsLayout = event.xEvent?.needLayout == true && x.zoomAffectsLayout;
    final yNeedsLayout = event.yEvent?.needLayout == true && y.zoomAffectsLayout;
    return xNeedsLayout || yNeedsLayout;
  }

  void _onAxisChanged(AxisDim dim, ViewportEvent event) {
    if (_replayingAxisEvent) {
      return;
    }
    if (_batching) {
      _mergePending(dim, event);
      return;
    }
    notify(CoordViewportEvent(xEvent: dim == AxisDim.x ? event : null, yEvent: dim == AxisDim.y ? event : null));
  }

  void _mergePending(AxisDim dim, ViewportEvent event) {
    if (dim == AxisDim.x) {
      _pendingXEvent = _mergeEvent(_pendingXEvent, event);
      return;
    }
    _pendingYEvent = _mergeEvent(_pendingYEvent, event);
  }

  ViewportEvent _mergeEvent(ViewportEvent? oldEvent, ViewportEvent newEvent) {
    if (oldEvent == ViewportEvent.zoomChange || newEvent == ViewportEvent.zoomChange) {
      return ViewportEvent.zoomChange;
    }
    return ViewportEvent.scrollChange;
  }

  void _flushPending() {
    final xEvent = _pendingXEvent;
    final yEvent = _pendingYEvent;
    _pendingXEvent = null;
    _pendingYEvent = null;
    if (xEvent == null && yEvent == null) {
      return;
    }
    _replayingAxisEvent = true;
    try {
      if (xEvent != null) {
        x.notify(xEvent);
      }
      if (yEvent != null) {
        y.notify(yEvent);
      }
    } finally {
      _replayingAxisEvent = false;
    }
    notify(CoordViewportEvent(xEvent: xEvent, yEvent: yEvent));
  }

  ViewportEvent? _eventDiff(_ViewportState oldState, Viewport viewport) {
    final zoomChanged =
        !_sameValue(viewport, oldState.zoom, viewport.zoom) ||
        !_sameValue(viewport, oldState.viewSize, viewport.viewSize) ||
        !_sameValue(viewport, oldState.minZoom, viewport.minZoom) ||
        !_sameValue(viewport, oldState.maxZoom, viewport.maxZoom) ||
        !_sameValue(viewport, oldState.minScroll, viewport.minScroll) ||
        !_sameValue(viewport, oldState.maxScroll, viewport.maxScroll) ||
        !_sameValue(viewport, oldState.contentLength, viewport.contentLength);
    final scrollChanged = !_sameValue(viewport, oldState.scroll, viewport.scroll);
    if (zoomChanged) {
      return ViewportEvent.zoomChange;
    }
    if (scrollChanged) {
      return ViewportEvent.scrollChange;
    }
    return null;
  }

  bool _sameValue(Viewport viewport, double a, double b) {
    return a == b || viewport.near(a, b);
  }
}

/// 轴坐标需要投影为二维像素坐标的视口
///
/// 轴视口只管理数据范围和缩放状态
/// 二维内容已经在布局阶段完成投影 因此不再应用轴向变换
final class ProjectedCoordViewport extends CoordViewport {
  Size _contentViewSize = const Size(1, 1);

  ProjectedCoordViewport({required super.x, required super.y});

  void setContentViewSize(Size size) {
    _contentViewSize = size;
  }

  @override
  Size get contentViewSize => _contentViewSize;

  @override
  Offset contentToView(Offset point) => point;

  @override
  Offset viewToContent(Offset point) => point;

  @override
  Offset get contentScale => const Offset(1, 1);
}

/// 无限二维画布的相机控制器
final class WorldCamera extends CoordViewport {
  WorldCamera({
    Size viewSize = const Size(1, 1),
    Offset position = Offset.zero,
    double zoom = 1,
    double minZoom = 0.2,
    double maxZoom = 10,
    bool enableScroll = true,
    bool enableZoom = true,
  }) : super(
         x: InfiniteViewport(
           viewSize: viewSize.width,
           scroll: position.dx,
           zoom: zoom,
           minZoom: minZoom,
           maxZoom: maxZoom,
           enableScroll: enableScroll,
           enableZoom: enableZoom,
         ),
         y: InfiniteViewport(
           viewSize: viewSize.height,
           scroll: position.dy,
           zoom: zoom,
           minZoom: minZoom,
           maxZoom: maxZoom,
           enableScroll: enableScroll,
           enableZoom: enableZoom,
         ),
       );

  Offset get position => Offset(x.scroll, y.scroll);

  Offset get scale => Offset(x.zoom, y.zoom);

  bool scrollByView(Offset delta) {
    if (!delta.dx.isFinite || !delta.dy.isFinite) {
      throw ArgumentError('delta($delta) must be finite');
    }
    var changed = false;
    batch(() {
      changed = x.scrollByView(delta.dx) || changed;
      changed = y.scrollByView(delta.dy) || changed;
    });
    return changed;
  }

  bool scrollTo(Offset position) {
    if (!position.dx.isFinite || !position.dy.isFinite) {
      throw ArgumentError('position($position) must be finite');
    }
    var changed = false;
    batch(() {
      changed = x.scrollTo(position.dx) || changed;
      changed = y.scrollTo(position.dy) || changed;
    });
    return changed;
  }

  bool zoomAtView(double zoom, [Offset? viewPoint]) {
    final fixedView = viewPoint ?? Offset(x.viewSize / 2, y.viewSize / 2);
    if (!zoom.isFinite ||
        !fixedView.dx.isFinite ||
        !fixedView.dy.isFinite ||
        fixedView.dx < 0 ||
        fixedView.dx > x.viewSize ||
        fixedView.dy < 0 ||
        fixedView.dy > y.viewSize) {
      throw ArgumentError('zoom($zoom) and viewPoint($fixedView) are invalid');
    }
    var changed = false;
    batch(() {
      changed = x.zoomAtView(zoom, fixedView.dx) || changed;
      changed = y.zoomAtView(zoom, fixedView.dy) || changed;
    });
    return changed;
  }
}

final class _ViewportState {
  final double viewSize;
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final double scroll;
  final double minScroll;
  final double maxScroll;
  final double contentLength;

  const _ViewportState({
    required this.viewSize,
    required this.zoom,
    required this.minZoom,
    required this.maxZoom,
    required this.scroll,
    required this.minScroll,
    required this.maxScroll,
    required this.contentLength,
  });

  factory _ViewportState.snapshot(Viewport viewport) {
    return _ViewportState(
      viewSize: viewport.viewSize,
      zoom: viewport.zoom,
      minZoom: viewport.minZoom,
      maxZoom: viewport.maxZoom,
      scroll: viewport.scroll,
      minScroll: viewport.minScroll,
      maxScroll: viewport.maxScroll,
      contentLength: viewport.contentLength,
    );
  }
}

/// 约定：
/// 1. scroll 表示“内容坐标系中，当前视口起点的位置”
/// 2. contentToWindow / windowToContent 负责在“内容坐标系”和“窗口坐标系”之间转换
/// 3. 对于有限视口：内容长度 = windowSize * zoom
/// 4. 对于无限视口：1个内容单位映射到 zoom 个窗口像素
sealed class Viewport extends BroadcastObs<ViewportEvent> with FreezeMixin {
  static const double defaultEpsilon = 1e-9;

  bool _enableScroll;
  bool _enableZoom;

  double _zoom;
  double _minZoom;
  double _maxZoom;

  double _viewSize;

  double _scroll;
  double _minScroll;
  double _maxScroll;

  Viewport({
    bool enableScroll = true,
    bool enableZoom = true,
    double viewSize = 1,
    double zoom = 1,
    double minZoom = 1,
    double maxZoom = 1,
    double scroll = 0,
    double minScroll = 0,
    double maxScroll = 1000,
  }) : _enableZoom = enableZoom,
       _enableScroll = enableScroll,
       _viewSize = viewSize,
       _zoom = zoom,
       _minZoom = minZoom,
       _maxZoom = maxZoom,
       _scroll = scroll,
       _minScroll = minScroll,
       _maxScroll = maxScroll,
       super(lowToHigh: true) {
    _validateState(
      windowSize: viewSize,
      zoom: zoom,
      minZoom: minZoom,
      maxZoom: maxZoom,
      scroll: scroll,
      minScroll: minScroll,
      maxScroll: maxScroll,
    );
  }

  static void _validateState({
    required double windowSize,
    required double zoom,
    required double minZoom,
    required double maxZoom,
    required double scroll,
    required double minScroll,
    required double maxScroll,
  }) {
    checkArgument(windowSize.isFinite && windowSize > 0, message: 'windowSize($windowSize) must be finite and > 0');
    checkArgument(minZoom.isFinite && minZoom > 0, message: 'minZoom($minZoom) must be finite and > 0');
    checkArgument(!maxZoom.isNaN, message: 'maxZoom must not be NaN');
    checkArgument(zoom.isFinite, message: 'zoom($zoom) must be finite');
    checkArgument(scroll.isFinite, message: 'scroll($scroll) must be finite');
    checkArgument(!minScroll.isNaN && minScroll != double.infinity, message: 'minScroll($minScroll) is invalid');
    checkArgument(
      !maxScroll.isNaN && maxScroll != double.negativeInfinity,
      message: 'maxScroll($maxScroll) is invalid',
    );
    checkArgument(maxZoom >= minZoom, message: 'maxZoom($maxZoom) must be >= minZoom($minZoom)');
    checkArgument(maxScroll >= minScroll, message: 'maxScroll($maxScroll) must be >= minScroll($minScroll)');
    checkArgument(zoom >= minZoom && zoom <= maxZoom, message: 'zoom($zoom) must be in [$minZoom, $maxZoom]');
    checkArgument(
      scroll >= minScroll && scroll <= maxScroll,
      message: 'scroll($scroll) must be in [$minScroll, $maxScroll]',
    );
  }

  bool near(double a, double b, [double eps = defaultEpsilon]) {
    return a == b || (a - b).abs() <= eps;
  }

  @override
  void notify(ViewportEvent tmpValue) {
    if (isFreeze) {
      return;
    }
    super.notify(tmpValue);
  }

  bool get enableScroll => _enableScroll;

  void setEnableScroll(bool value) {
    _enableScroll = value;
  }

  bool get enableZoom => _enableZoom;

  void setEnableZoom(bool value) {
    _enableZoom = value;
  }

  double get zoom => _zoom;

  void setZoom(double value) {
    zoomAtView(value);
  }

  double get minZoom => _minZoom;

  void setMinZoom(double value);

  double get maxZoom => _maxZoom;

  void setMaxZoom(double value);

  double get viewSize => _viewSize;

  void setViewSize(double value);

  double get maxScroll => _maxScroll;

  void setMaxScroll(double value);

  double get minScroll => _minScroll;

  void setMinScroll(double value);

  double get scroll => _scroll;

  void setScroll(double value) {
    scrollTo(value);
  }

  void _setZoom(double value) {
    _zoom = value;
  }

  void _setMinZoom(double value) {
    _minZoom = value;
  }

  void _setMaxZoom(double value) {
    _maxZoom = value;
  }

  void _setViewSize(double value) {
    _viewSize = value;
  }

  void _setMinScroll(double value) {
    _minScroll = value;
  }

  void _setMaxScroll(double value) {
    _maxScroll = value;
  }

  void _setScroll(double value) {
    _scroll = value;
  }

  double get contentLength;

  bool get isContentUnbounded;

  bool get zoomAffectsLayout;

  double get contentScale;

  double pixelOf(double t);

  double normalizeOf(double pixel, {bool includeScroll = true});

  /// 当前视口在整条内容上的归一化区间 `[0, 1]`
  NormalizedRange get dataRange;

  /// content 坐标 -> view 坐标
  double contentToView(double contentPos);

  /// view 坐标 -> content 坐标
  double viewToContent(double viewPos);

  void reset({double zoom = 1.0, double scroll = 0.0});

  /// 按 scroll 增量滚动
  /// delta > 0 查看更后面的内容
  /// delta < 0 查看更前面的内容
  bool scrollBy(double delta) {
    if (!delta.isFinite) {
      throw ArgumentError('delta($delta) must be finite');
    }
    if (near(delta, 0.0)) {
      return false;
    }
    return scrollTo(scroll + delta);
  }

  /// 按窗口像素增量滚动
  bool scrollByView(double delta) {
    if (!delta.isFinite) {
      throw ArgumentError('delta($delta) must be finite');
    }
    return scrollBy(viewToContent(delta) - viewToContent(0.0));
  }

  bool scrollTo(double newScroll);

  bool scrollToData(Normalized value, {bool center = false});

  /// 在窗口坐标处缩放
  /// 语义：直接缩放到 [newZoom]
  bool zoomAtView(double newZoom, [double? windowViewPoint]);

  /// 在某个数据点缩放，并尽量保持它在窗口中的位置不变
  /// 语义：直接缩放到 [newZoom]
  bool zoomAtData(double newZoom, [double? dataPoint, double? windowViewPoint]);

  bool zoomToRange(NormalizedRange range);

  @protected
  double clampScroll(double value) {
    if (!value.isFinite) {
      throw ArgumentError('scroll($value) must be finite');
    }
    if (value < minScroll) return minScroll;
    if (value > maxScroll) return maxScroll;
    return value;
  }

  @protected
  void notifyByDiff({required double oldZoom, required double oldScroll, bool layoutChanged = false}) {
    final zoomChanged = !near(oldZoom, zoom);
    final scrollChanged = !near(oldScroll, scroll);
    final needLayout = layoutChanged || zoomChanged;

    if (!zoomChanged && !scrollChanged && !layoutChanged) {
      return;
    }

    if (needLayout) {
      notify(ViewportEvent.zoomChange);
    } else if (scrollChanged) {
      notify(ViewportEvent.scrollChange);
    }
  }
}

enum ViewportEvent {
  scrollChange(false),
  zoomChange(true),
  ;

  final bool needLayout;

  const ViewportEvent(this.needLayout);
}

///ViewSize 不会改变
///改变的是平移和画布的大小
final class FiniteViewport extends Viewport {
  final double minData;
  final double maxData;

  FiniteViewport({
    this.minData = 0.0,
    this.maxData = 1.0,
    super.viewSize,
    super.enableScroll,
    super.enableZoom,
    super.maxZoom,
    super.zoom = 1.0,
    super.scroll = 0.0,
  }) : super(minZoom: 1.0, minScroll: 0.0, maxScroll: double.infinity) {
    checkArgument(maxData > minData, message: 'maxData($maxData) must be > minData($minData)');
    checkArgument(zoom >= 1.0, message: 'zoom($zoom) must be >= 1.0');
    checkArgument(maxZoom >= 1.0, message: 'maxZoom($maxZoom) must be >= 1.0');

    final clampedZoom = zoom.clamp(1.0, maxZoom);
    final clampedScroll = _clampScroll(scroll, zoom: clampedZoom);
    _setZoom(clampedZoom);
    _setScroll(clampedScroll);
  }

  @override
  void setViewSize(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError('windowSize($value) must be finite and > 0');
    }
    if (near(value, viewSize)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setViewSize(value);
      _setScroll(_clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setMaxZoom(double value) {
    if (value.isNaN || value < 1.0) {
      throw ArgumentError('maxZoom($value) must be >= 1.0');
    }
    if (near(value, maxZoom)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMaxZoom(value);
      if (zoom > maxZoom) {
        _setZoom(maxZoom);
      }
      _setScroll(_clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setMinZoom(double value) {
    if (!near(value, 1.0)) {
      throw UnsupportedError('FiniteViewport.minZoom is fixed to 1.0');
    }
    if (near(minZoom, 1.0)) return;
    _setMinZoom(1.0);
  }

  @override
  void setMinScroll(double value) {
    if (!near(value, 0.0)) {
      throw UnsupportedError('FiniteViewport.minScroll is fixed to 0.0');
    }
  }

  @override
  void setMaxScroll(double value) {
    if (!near(value, maxScroll)) {
      throw UnsupportedError('FiniteViewport.maxScroll is derived from viewSize and zoom');
    }
  }

  @override
  double get maxScroll => contentLength - viewSize;

  @override
  double get contentLength => viewSize * zoom;

  @override
  bool get isContentUnbounded => false;

  @override
  bool get zoomAffectsLayout => true;

  @override
  double get contentScale => 1;

  double get dataDiff => maxData - minData;

  /// 每 1 数据单位对应多少 content 像素
  double get dataUnit => contentLength / dataDiff;

  /// 每 1 content 像素对应多少数据单位
  double get pixelUnit => dataDiff / contentLength;

  double get maxAxisSize => viewSize * maxZoom;

  double get viewStartPixel => scroll;

  double get viewEndPixel => scroll + viewSize;

  /// 内容坐标中的可见范围
  DoubleRange get viewRange => DoubleRange(viewStartPixel, viewEndPixel);

  @override
  NormalizedRange get dataRange {
    final start = normalizeOf(viewStartPixel, includeScroll: false);
    final end = normalizeOf(viewEndPixel, includeScroll: false);
    return NormalizedRange.of(start, end);
  }

  double get currentCenterData {
    final centerWindowPx = viewSize / 2.0;
    return viewToData(centerWindowPx).clamp(minData, maxData);
  }

  double get currentStartData {
    return contentToData(viewStartPixel).clamp(minData, maxData);
  }

  double get currentEndData {
    return contentToData(viewEndPixel).clamp(minData, maxData);
  }

  double dataToContent(double value) => (value - minData) * dataUnit;

  double contentToData(double contentPx) => minData + contentPx * pixelUnit;

  double dataToView(double value) => contentToView(dataToContent(value));

  double viewToData(double windowPx) => contentToData(viewToContent(windowPx));

  @override
  double contentToView(double contentPos) => contentPos - scroll;

  @override
  double viewToContent(double viewPos) => viewPos + scroll;

  @override
  double pixelOf(double t) => contentLength * t.clamp(0.0, 1.0);

  @override
  double normalizeOf(double pixel, {bool includeScroll = true}) {
    if (contentLength <= 0) return 0.0;
    final contentPx = includeScroll ? viewToContent(pixel) : pixel;
    return (contentPx / contentLength).clamp(0.0, 1.0);
  }

  @override
  void reset({double zoom = 1.0, double scroll = 0.0}) {
    final oldZoom = this.zoom;
    final oldScroll = this.scroll;

    batchFreeze(() {
      final targetZoom = zoom.clamp(1.0, maxZoom);
      _setZoom(targetZoom);
      _setScroll(_clampScroll(scroll, zoom: targetZoom));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  bool scrollTo(double newScroll) {
    if (!enableScroll) {
      return false;
    }
    if (!newScroll.isFinite) {
      throw ArgumentError('scroll($newScroll) must be finite');
    }
    final clamped = _clampScroll(newScroll);
    if (near(clamped, scroll)) return false;

    _setScroll(clamped);
    notify(ViewportEvent.scrollChange);
    return true;
  }

  @override
  bool scrollToData(double value, {bool center = false}) {
    if (value < minData || value > maxData) {
      throw ArgumentError('value($value) must be in [$minData, $maxData]');
    }
    final contentPx = dataToContent(value);
    final targetWindowPx = center ? viewSize / 2.0 : 0.0;
    return scrollTo(contentPx - targetWindowPx);
  }

  bool scrollToPos(Normalized value, {bool center = false}) {
    if (value < 0 || value > 1) {
      throw ArgumentError('value($value) must be in [0, 1]');
    }
    final targetWindowPx = center ? viewSize / 2.0 : 0.0;
    return scrollTo(pixelOf(value) - targetWindowPx);
  }

  @override
  bool zoomAtView(double newZoom, [double? windowViewPoint]) {
    windowViewPoint ??= viewSize / 2.0;
    if (windowViewPoint < 0 || windowViewPoint > viewSize) {
      throw ArgumentError('windowViewPoint($windowViewPoint) must be in [0, $viewSize]');
    }
    return zoomAtData(newZoom, viewToData(windowViewPoint), windowViewPoint);
  }

  @override
  bool zoomAtData(double newZoom, [double? dataPoint, double? windowViewPoint]) {
    if (!enableZoom) return false;
    if (!newZoom.isFinite) {
      throw ArgumentError('zoom($newZoom) must be finite');
    }

    dataPoint ??= currentCenterData;
    if (dataPoint < minData || dataPoint > maxData) {
      throw ArgumentError('dataPoint($dataPoint) must be in [$minData, $maxData]');
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    final targetZoom = newZoom.clamp(1.0, maxZoom);
    if (near(targetZoom, oldZoom)) return false;

    final oldContentPx = dataToContent(dataPoint);
    windowViewPoint ??= contentToView(oldContentPx);

    batchFreeze(() {
      _setZoom(targetZoom);
      final newContentPx = dataToContent(dataPoint!);
      _setScroll(_clampScroll(newContentPx - windowViewPoint!));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
    return true;
  }

  @override
  bool zoomToRange(NormalizedRange range) {
    final start = range.start.value;
    final end = range.end.value;

    if (start < 0 || start > 1) {
      throw ArgumentError('range.start($start) must be in [0, 1]');
    }
    if (end < 0 || end > 1) {
      throw ArgumentError('range.end($end) must be in [0, 1]');
    }
    if (end <= start) {
      throw ArgumentError('range($range) must satisfy end > start');
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    final span = end - start;
    final newZoom = (1.0 / span).clamp(1.0, maxZoom);

    batchFreeze(() {
      _setZoom(newZoom);
      _setScroll(_clampScroll(pixelOf(start)));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
    return !near(oldZoom, zoom) || !near(oldScroll, scroll);
  }

  double _clampScroll(double value, {double? zoom}) {
    final z = zoom ?? this.zoom;
    final axisLength = viewSize * z;
    final maxScroll = math.max(0.0, axisLength - viewSize);
    return value.clamp(0.0, maxScroll);
  }
}

///viewSize 不会发生改变
///改变的内容的缩放和偏移
final class InfiniteViewport extends Viewport {
  InfiniteViewport({
    super.viewSize,
    super.enableScroll,
    super.enableZoom = true,
    super.minZoom = 0.2,
    super.maxZoom = 10.0,
    super.zoom = 1.0,
    super.minScroll = double.negativeInfinity,
    super.maxScroll = double.infinity,
    super.scroll = 0.0,
  }) {
    checkArgument(minZoom > 0, message: 'minZoom($minZoom) must be > 0');
    checkArgument(maxZoom >= minZoom, message: 'maxZoom($maxZoom) must be >= minZoom($minZoom)');

    _setZoom(zoom.clamp(minZoom, maxZoom));
    _setScroll(clampScroll(scroll));
  }

  @override
  void setMinZoom(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError('minZoom($value) must be finite and > 0');
    }
    if (value > maxZoom) {
      throw ArgumentError('minZoom($value) must be <= maxZoom($maxZoom)');
    }
    if (near(minZoom, value)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMinZoom(value);
      _setZoom(zoom.clamp(minZoom, maxZoom));
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setMaxZoom(double value) {
    if (value.isNaN || value <= 0) {
      throw ArgumentError('maxZoom($value) must be > 0');
    }
    if (value < minZoom) {
      throw ArgumentError('maxZoom($value) must be >= minZoom($minZoom)');
    }
    if (near(maxZoom, value)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMaxZoom(value);
      _setZoom(zoom.clamp(minZoom, maxZoom));
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setViewSize(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError('windowSize($value) must be finite and > 0');
    }
    if (near(viewSize, value)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    _setViewSize(value);

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setMinScroll(double value) {
    if (value.isNaN || value == double.infinity) {
      throw ArgumentError('minScroll($value) is invalid');
    }
    if (value > maxScroll) {
      throw ArgumentError('minScroll($value) must be <= maxScroll($maxScroll)');
    }
    if (near(minScroll, value)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMinScroll(value);
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void setMaxScroll(double value) {
    if (value.isNaN || value == double.negativeInfinity) {
      throw ArgumentError('maxScroll($value) is invalid');
    }
    if (value < minScroll) {
      throw ArgumentError('maxScroll($value) must be >= minScroll($minScroll)');
    }
    if (near(maxScroll, value)) return;

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMaxScroll(value);
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  void reset({double zoom = 1.0, double scroll = 0.0}) {
    if (!zoom.isFinite || !scroll.isFinite) {
      throw ArgumentError('zoom($zoom) and scroll($scroll) must be finite');
    }
    final oldZoom = this.zoom;
    final oldScroll = this.scroll;

    batchFreeze(() {
      _setZoom(zoom.clamp(minZoom, maxZoom));
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  bool scrollTo(double newScroll) {
    if (!enableScroll) return false;
    if (!newScroll.isFinite) {
      throw ArgumentError('scroll($newScroll) must be finite');
    }

    final clampedValue = clampScroll(newScroll);
    if (near(clampedValue, scroll)) {
      return false;
    }

    _setScroll(clampedValue);
    notify(ViewportEvent.scrollChange);
    return true;
  }

  /// 让内容中的某点移动到视口中的指定位置
  bool scrollToWorld(double world, {double? view}) {
    if (!world.isFinite) {
      throw ArgumentError('world($world) must be finite');
    }
    view ??= viewSize / 2.0;
    if (view < 0 || view > viewSize) {
      throw ArgumentError('view($view) must be in [0, $viewSize]');
    }
    return scrollTo(world - view / zoom);
  }

  @override
  bool zoomAtView(double newZoom, [double? view]) {
    if (!enableZoom) return false;
    if (!newZoom.isFinite) {
      throw ArgumentError('zoom($newZoom) must be finite');
    }

    view ??= viewSize / 2.0;
    if (view < 0 || view > viewSize) {
      throw ArgumentError('view($view) must be in [0, $viewSize]');
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    final targetZoom = newZoom.clamp(minZoom, maxZoom);
    if (near(targetZoom, oldZoom)) return false;

    final world = viewToContent(view);

    batchFreeze(() {
      _setZoom(targetZoom);
      _setScroll(clampScroll(world - view! / zoom));
    });
    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
    return true;
  }

  bool zoomAtWorld(double newZoom, [double? world]) {
    world ??= centerWorld;
    return zoomAtData(newZoom, world, contentToView(world));
  }

  @override
  bool zoomAtData(double newZoom, [double? dataPoint, double? windowViewPoint]) {
    if (!enableZoom) return false;
    if (!newZoom.isFinite) {
      throw ArgumentError('zoom($newZoom) must be finite');
    }
    final world = dataPoint ?? centerWorld;
    final view = windowViewPoint ?? contentToView(world);
    if (!world.isFinite || !view.isFinite) {
      throw ArgumentError('dataPoint($world) and windowViewPoint($view) must be finite');
    }

    final oldZoom = zoom;
    final oldScroll = scroll;
    final targetZoom = newZoom.clamp(minZoom, maxZoom);
    if (near(targetZoom, oldZoom)) return false;

    batchFreeze(() {
      _setZoom(targetZoom);
      _setScroll(clampScroll(world - view / zoom));
    });
    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
    return true;
  }

  bool zoomTo(double newZoom, {double? fixedView}) {
    return zoomAtView(newZoom, fixedView);
  }

  void setScrollBounds({double? minScroll, double? maxScroll}) {
    final nextMin = minScroll ?? this.minScroll;
    final nextMax = maxScroll ?? this.maxScroll;

    if (nextMax < nextMin) {
      throw ArgumentError('maxScroll($nextMax) must be >= minScroll($nextMin)');
    }
    if (nextMin.isNaN || nextMin == double.infinity || nextMax.isNaN || nextMax == double.negativeInfinity) {
      throw ArgumentError('scroll bounds [$nextMin, $nextMax] are invalid');
    }
    if (near(nextMin, this.minScroll) && near(nextMax, this.maxScroll)) {
      return;
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMinScroll(nextMin);
      _setMaxScroll(nextMax);
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  void setZoomBounds(double min, double max) {
    if (!min.isFinite || min <= 0) {
      throw ArgumentError('minZoom($min) must be finite and > 0');
    }
    if (max.isNaN || max < min) {
      throw ArgumentError('maxZoom($max) must be >= minZoom($min)');
    }
    if (near(min, minZoom) && near(max, maxZoom)) {
      return;
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    batchFreeze(() {
      _setMinZoom(min);
      _setMaxZoom(max);
      _setZoom(zoom.clamp(minZoom, maxZoom));
      _setScroll(clampScroll(scroll));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);
  }

  @override
  double viewToContent(double viewPos) => viewPos / zoom + scroll;

  @override
  double contentToView(double contentPos) => (contentPos - scroll) * zoom;

  @override
  NormalizedRange get dataRange => NormalizedRange.full;

  /// 在 InfiniteViewport 中，全局 dataRange 是无限的，
  /// 因此这里把归一化定义为“当前可见 contentRange 内的局部归一化”。
  ///
  /// - includeScroll = true: 传入 view 坐标（像素），先换算成 content 坐标再归一化
  /// - includeScroll = false: 传入的已经是当前 content 坐标
  @override
  double normalizeOf(double pixel, {bool includeScroll = true}) {
    final start = scroll;
    final length = visibleContentLength;
    if (length <= 0 || !length.isFinite) {
      return 0.0;
    }
    final content = includeScroll ? (pixel / zoom + scroll) : pixel;
    return ((content - start) / length).clamp(0.0, 1.0);
  }

  /// 把当前可见 contentRange 内的局部归一化值映射到 content 坐标
  @override
  double pixelOf(double t) {
    checkArgument(t >= 0 && t <= 1, message: 't($t) must be in [0,1]');
    return scroll + t * visibleContentLength;
  }

  @override
  double get contentLength => double.infinity;

  @override
  bool get isContentUnbounded => true;

  @override
  bool get zoomAffectsLayout => false;

  @override
  double get contentScale => zoom;

  double get visibleContentLength => viewSize / zoom;

  DoubleRange get viewRange => DoubleRange(0.0, viewSize);

  DoubleRange get contentRange => DoubleRange(viewToContent(0.0), viewToContent(viewSize));

  double get centerWorld => viewToContent(viewSize / 2.0);

  @override
  bool scrollToData(Normalized value, {bool center = false}) {
    checkArgument(value >= 0 && value <= 1, message: 'value must in [0,1]');
    final targetView = center ? (viewSize / 2.0) : 0.0;
    final targetWorld = scroll + value * visibleContentLength;
    return scrollToWorld(targetWorld, view: targetView);
  }

  @override
  bool zoomToRange(NormalizedRange range) {
    final start = range.start;
    final end = range.end;

    checkArgument(start >= 0 && start <= 1, message: 'range.start must be in [0,1]');
    checkArgument(end >= 0 && end <= 1, message: 'range.end must be in [0,1]');
    checkArgument(end >= start, message: 'range.end($end) must be >= range.start($start)');

    final span = end - start;
    if (near(span, 0.0)) {
      return false;
    }

    final oldZoom = zoom;
    final oldScroll = scroll;

    final currentVisibleLength = visibleContentLength;
    final targetVisibleLength = currentVisibleLength * span;
    final targetZoom = (viewSize / targetVisibleLength).clamp(minZoom, maxZoom);

    final targetStartWorld = oldScroll + start * currentVisibleLength;

    batchFreeze(() {
      _setZoom(targetZoom);
      _setScroll(clampScroll(targetStartWorld));
    });

    notifyByDiff(oldZoom: oldZoom, oldScroll: oldScroll, layoutChanged: true);

    return !(near(oldZoom, zoom) && near(oldScroll, scroll));
  }
}
