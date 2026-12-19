import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:vector_math/vector_math_64.dart';

///该类负责将Flutter原生的布局、渲染流程映射到我们的ChartRender中
final class RenderAdapter extends RenderBox
    with AnimSchedulerHostMixin, WidgetsBindingObserver
    implements Disposable, ViewParent {
  Context? _context;
  late final AttachInfo attachInfo;
  ComponentBridge bridge;
  final Paint _paint = Paint();

  TickerProvider _tickerProvider;
  ChartOption option;
  ChartController controller;
  ViewNode? _rootView;
  ViewNode? _paintedRootView;
  Rect bound = Rect.zero;
  bool _inLayout = false;
  bool _relayoutRequestedDuringLayout = false;
  double _devicePixelRatio;

  FrameStatus _frameStatus = FrameStatus.none;
  bool _frameCallbackScheduled = false;
  bool _disposed = false;
  int _frameGeneration = 0;
  int _scheduledGeneration = 0;

  @internal
  ViewNode? get paintedRootView => attached && identical(_rootView, _paintedRootView) ? _paintedRootView : null;

  RenderAdapter(this._tickerProvider, this.option, this.controller, this.bridge, this._devicePixelRatio) {
    attachInfo = const AttachInfo();
    _context = chartScope.getOrCreateContext(controller, option, _devicePixelRatio, bridge, this);
    _initContextAndTree(_context);
  }

  void _initContextAndTree(Context? c) {
    if (c == null) {
      return;
    }
    final token = c.captureLifecycleToken();
    unawaited(() async {
      await c.initContext();
      if (!identical(_context, c) || !c.isLifecycleTokenActive(token) || _disposed) {
        return;
      }
      _initRenderTree();
    }());
  }

  void _initRenderTree() {
    var rootView = _context?.viewManager.rootView;
    setNewRootView(rootView);
    if (rootView == null) {
      return;
    }
    rootView.parent = this;

    rootView.created(attachInfo);

    if (owner != null) {
      rootView.requestLayout(LayoutReason.dataChange);
    }
  }

  void onUpdateRender(
    TickerProvider provider,
    ChartOption option,
    ChartController controller,
    ComponentBridge bridge,
    double devicePixelRatio,
  ) {
    if (!identical(_tickerProvider, provider)) {
      _tickerProvider = provider;
      disposeTicker();
      if (attached) {
        resumeTickerIfNeeded();
      }
    }
    if (option != this.option ||
        controller != this.controller ||
        bridge != this.bridge ||
        devicePixelRatio != _devicePixelRatio) {
      // 运行时结构等价（Mark/Coord/Composition 等均为同一实例）时只更新配置引用与 DPR
      if (identical(controller, this.controller) &&
          identical(bridge, this.bridge) &&
          option.isRuntimeCompatible(this.option)) {
        if (option != this.option) {
          this.option = option;
          _context?.updateOption(option);
        }
        if (devicePixelRatio != _devicePixelRatio) {
          _devicePixelRatio = devicePixelRatio;
          _context?.updateDevicePixelRatio(devicePixelRatio);
          _rootView?.memoryPressure();
          requestNextFrame(FrameStatus.repaint);
        }
        return;
      }
      final oldBridge = this.bridge;
      final oldContext = _context;
      final oldContextRoot = oldContext?.viewManager.rootView;
      if (attached && !identical(oldBridge, bridge) && oldBridge.keyFocusNode.onKeyEvent == handleKeyEvent) {
        oldBridge.keyFocusNode.onKeyEvent = null;
      }
      this.controller = controller;
      this.bridge = bridge;
      this.option = option;
      _devicePixelRatio = devicePixelRatio;
      if (attached && !identical(oldBridge, bridge)) {
        bridge.keyFocusNode.onKeyEvent = handleKeyEvent;
      }
      _invalidateVsync();
      clearAnimation();
      final detachedRoot = _rootView;
      _rootView = null;
      _paintedRootView = null;
      oldContext?.dispose();
      if (detachedRoot != null && !identical(detachedRoot, oldContextRoot) && !detachedRoot.isNodeDisposed) {
        detachedRoot.dispose();
      }
      bound = Rect.zero;
      _inLayout = false;
      _relayoutRequestedDuringLayout = false;
      _reason = null;
      _lastLayoutData = null;
      _context = chartScope.getOrCreateContext(controller, option, _devicePixelRatio, bridge, this);
      _initContextAndTree(_context);
    }
  }

  bool get ignoreGestureEvent => _inLayout || _rootView == null;

  @override
  bool get canLaunchTicker => attached && !_disposed;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    WidgetsBinding.instance.addObserver(this);
    bridge.keyFocusNode.onKeyEvent = handleKeyEvent;
    resumeTickerIfNeeded();
    if (_frameStatus != FrameStatus.none && !_frameCallbackScheduled) {
      requestNextFrame(_frameStatus);
    }
  }

  @override
  void detach() {
    disposeTicker();
    if (bridge.keyFocusNode.onKeyEvent == handleKeyEvent) {
      bridge.keyFocusNode.onKeyEvent = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    super.detach();
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (!attached || _inLayout || _rootView == null || !hasSize) {
      return;
    }
    final c = _context;
    if (c == null) {
      return;
    }
    _context?.gestureDispatcher.dispatchGestureEvent(c, event, entry);
  }

  KeyEventResult handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!attached || _inLayout || _rootView == null || !hasSize) {
      return KeyEventResult.ignored;
    }
    final c = _context;
    if (c == null) {
      return KeyEventResult.ignored;
    }
    return c.gestureDispatcher.dispatchKeyEvent(c, event);
  }

  void requestNextFrame(FrameStatus status) {
    if (_disposed) {
      return;
    }
    _frameStatus = _mergeFrameStatus(_frameStatus, status);
    if (_frameStatus == FrameStatus.none || !attached) {
      return;
    }
    if (_frameCallbackScheduled) {
      return;
    }
    final phase = SchedulerBinding.instance.schedulerPhase;
    // 空闲、动画回调及微任务阶段尚未进入绘制流水线，可直接标记脏状态避免额外帧回调与闭包分配
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.transientCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      _applyFrameStatus();
      return;
    }
    _frameCallbackScheduled = true;
    _scheduledGeneration = _frameGeneration;
    SchedulerBinding.instance.scheduleFrameCallback(_onVsyncTickCallback);
  }

  void _clearVsync() {
    _frameStatus = FrameStatus.none;
    _frameCallbackScheduled = false;
  }

  void _invalidateVsync() {
    _frameGeneration++;
    _clearVsync();
  }

  void _onVsyncTickCallback(Duration elapsed) {
    if (!_frameCallbackScheduled || _scheduledGeneration != _frameGeneration) {
      return;
    }
    _frameCallbackScheduled = false;
    if (_disposed || !attached) {
      return;
    }
    _applyFrameStatus();
  }

  void _applyFrameStatus() {
    final old = _frameStatus;
    _frameStatus = FrameStatus.none;
    if (_disposed || !attached) {
      return;
    }
    if (old == FrameStatus.relayout) {
      markNeedsLayout();
    } else if (old == FrameStatus.repaint) {
      markNeedsPaint();
    }
  }

  FrameStatus _mergeFrameStatus(FrameStatus old, FrameStatus next) {
    if (old == FrameStatus.relayout || next == FrameStatus.relayout) {
      return FrameStatus.relayout;
    }
    if (old == FrameStatus.repaint || next == FrameStatus.repaint) {
      return FrameStatus.repaint;
    }
    return FrameStatus.none;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    /// 生命周期发生改变
  }

  @override
  void didChangePlatformBrightness() {
    //亮度发生改变
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    // 语言环境发生变化
  }

  @override
  void didHaveMemoryPressure() {
    // 系统内存紧张时沿视图树主动释放瓦片、整帧快照等原生缓存，后续绘制按需重建
    _rootView?.memoryPressure();
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidateVsync();
    clearAnimation();
    final c = _context;
    final contextRoot = c?.viewManager.rootView;
    final root = _rootView;
    if (c != null && !c.isDisposed) {
      c.dispatchEvent(LifecycleEvent(context: c, option: option, type: LifecycleType.dispose));
      c.dispose();
    }
    if (root != null && !identical(root, contextRoot) && !root.isNodeDisposed) {
      root.dispose();
    }
    _rootView = null;
    _paintedRootView = null;
    _context = null;
    super.dispose();
  }

  static const Size _fallbackUnboundedSize = Size(300, 300);

  Size _computeBoundedSize(BoxConstraints constraints) {
    final w = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.constrainWidth(_fallbackUnboundedSize.width);
    final h = constraints.hasBoundedHeight
        ? constraints.maxHeight
        : constraints.constrainHeight(_fallbackUnboundedSize.height);
    return Size(w, h);
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => false;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _computeBoundedSize(constraints);

  @override
  void performResize() {
    size = _computeBoundedSize(constraints);
  }

  @override
  void performLayout() {
    if (_inLayout) {
      return;
    }
    _inLayout = true;
    _relayoutRequestedDuringLayout = false;
    try {
      _layoutView(size);
    } finally {
      _inLayout = false;
      if (_relayoutRequestedDuringLayout) {
        _relayoutRequestedDuringLayout = false;
        requestNextFrame(FrameStatus.relayout);
      }
    }
    _scheduleLayoutReport();
  }

  LayoutReason? _reason;

  void _layoutView(Size newSize) {
    final rootView = _rootView;
    if (rootView == null) {
      return;
    }
    LayoutReason? reason = _reason;
    _reason = null;
    if (reason == null) {
      if (rootView.hasSize) {
        if (rootView.size.equal(newSize)) {
          reason = LayoutReason.other;
        } else {
          reason = LayoutReason.canvasSizeChange;
        }
      } else {
        reason = LayoutReason.firstLayout;
      }
    }

    final widthSpec = MeasureSpec.exactly(newSize.width);
    final heightSpec = MeasureSpec.exactly(newSize.height);
    bound = Rect.fromLTWH(0, 0, newSize.width, newSize.height);
    _dispatchLifecycle(LifecycleType.beforeLayout);
    rootView.measure(reason, widthSpec, heightSpec);
    rootView.layout(reason, 0, 0, newSize.width, newSize.height);
    _dispatchLifecycle(LifecycleType.afterLayout);
  }

  void _repaint() => requestNextFrame(FrameStatus.repaint);

  CanvasCounter? _counter;

  @override
  void paint(PaintingContext context, Offset offset) {
    _dispatchLifecycle(LifecycleType.beforeRender);

    final onDrawStats = option.advanceConfig.onDrawStats;
    final collectStats = onDrawStats != null;
    CanvasCounter? counter;
    Stopwatch? paintWatch;
    if (collectStats) {
      counter = _counter ??= CanvasCounter();
      counter.reset();
      paintWatch = Stopwatch()..start();
    }

    final cc = Canvas2(_repaint, context, counter: counter, directCanvas: true);
    final hasOffset = offset != Offset.zero;
    if (hasOffset) {
      cc.save();
      cc.translate(offset.dx, offset.dy);
    }
    try {
      final bc = _context?.option.theme.background;
      if (bc != null) {
        _paint.reset();
        _paint.color = bc;
        _paint.style = PaintingStyle.fill;
        cc.drawRect(bound, _paint);
      }
      final root = _rootView;
      root?.draw(cc);
      if (root?.hasSize == true) _paintedRootView = root;
    } finally {
      if (hasOffset) {
        cc.restore();
      }
    }
    paintWatch?.stop();
    _dispatchLifecycle(LifecycleType.afterRender);

    if (onDrawStats != null && counter != null) {
      onDrawStats(counter.snapshot(paintDurationMicros: paintWatch?.elapsedMicroseconds ?? 0));
    }
  }

  LayoutReason _mergeLayoutReason(LayoutReason? old, LayoutReason next) {
    if (old == null) {
      return next;
    }
    if (old.isForce && !next.isForce) {
      return old;
    }
    return next;
  }

  @override
  void requestLayout(LayoutReason reason) {
    _reason = _mergeLayoutReason(_reason, reason);
    if (_inLayout) {
      _relayoutRequestedDuringLayout = true;
      return;
    }
    requestNextFrame(FrameStatus.relayout);
  }

  @override
  ViewParent? getParent() => null;

  @override
  void repaintChild(RenderNode child, List<Rect>? childDirtyList) => requestNextFrame(FrameStatus.repaint);

  @override
  bool hitTestSelf(Offset position) => true;

  void setNewRootView(ViewNode? root) {
    if (root == _rootView) {
      return;
    }
    final old = _rootView;
    _rootView = root;
    _paintedRootView = null;
    _disposeRootView(old);
  }

  void _disposeRootView(ViewNode? oldRoot) {
    if (oldRoot == null) {
      return;
    }
    oldRoot.dispose();
  }

  void _dispatchLifecycle(LifecycleType type) {
    final c = _context;
    if (c == null) {
      return;
    }
    c.dispatchEvent(LifecycleEvent(context: c, option: option, type: type));
  }

  @override
  void onShouldCallRepaint() {
    requestNextFrame(FrameStatus.repaint);
  }

  @override
  TickerProvider getTickerProvider() => _tickerProvider;

  bool _reportLayout = false;
  ChartLayoutData? _lastLayoutData;

  void _scheduleLayoutReport() {
    if (_reportLayout) return;
    _reportLayout = true;
    final c = _context;
    final token = c?.captureLifecycleToken();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportLayout = false;
      if (!attached ||
          _disposed ||
          c == null ||
          token == null ||
          !identical(_context, c) ||
          !c.isLifecycleTokenActive(token)) {
        return;
      }
      _reportLayoutIfChanged();
    });
  }

  void _reportLayoutIfChanged() {
    if (!hasSize) return;
    final ancestorCtx = bridge.rootKey.currentContext;
    final ancestorRo = ancestorCtx?.findRenderObject();
    if (ancestorRo is! RenderBox || !ancestorRo.attached || !ancestorRo.hasSize) return;
    final selfBox = this;
    final selfSize = selfBox.size;
    final ancestorSize = ancestorRo.size;

    //自己相对祖先的位置：用 transform 计算 origin 在祖先坐标系的位置
    //等价于 selfBox.localToGlobal(Offset.zero, ancestor: ancestorRo)
    final m = selfBox.getTransformTo(ancestorRo);
    final v = m.transform3(Vector3.zero());
    final offsetToAncestor = Offset(v.x, v.y);

    final now = ChartLayoutData(canvasSize: selfSize, chartSize: ancestorSize, canvasOffset: offsetToAncestor);

    if (_lastLayoutData == null || !_almostEqual(_lastLayoutData!, now)) {
      _lastLayoutData = now;
      bridge.viewLayoutObs.value = now;
    }
  }

  bool _almostEqual(ChartLayoutData a, ChartLayoutData b) {
    const eps = 0.01;

    bool closeD(double x, double y) => (x - y).abs() < eps;

    bool closeSize(Size x, Size y) => closeD(x.width, y.width) && closeD(x.height, y.height);

    bool closeOffset(Offset x, Offset y) => closeD(x.dx, y.dx) && closeD(x.dy, y.dy);

    return closeSize(a.canvasSize, b.canvasSize) &&
        closeSize(a.chartSize, b.chartSize) &&
        closeOffset(a.canvasOffset, b.canvasOffset);
  }
}

enum FrameStatus { none, repaint, relayout }

enum RenderState {
  idle(-1),
  measuring(1),
  measured(2),
  inLayout(3),
  dirty(4),
  stable(5);

  final int order;

  const RenderState(this.order);
}

enum PaintResult { none, painted }
