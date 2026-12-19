import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import 'capture.dart';

int _chartControllerSeed = 0;

final class ChartController implements Disposable {
  final String id;
  final bool _ownedByChart;
  final FocusNode keyFocusNode;
  final ValueObs<ChartLayoutData> viewLayoutObs;
  final ValueObs<MouseCursor> mouseCursorObs;

  ChartOption? _option;
  Context? _context;
  ComponentBridge? _bridge;
  GlobalKey? _captureKey;
  bool _disposed = false;

  ChartController({String? id, FocusNode? focusNode})
    : id = id == null || id.isEmpty ? 'chart:${_chartControllerSeed++}' : id,
      _ownedByChart = focusNode == null,
      keyFocusNode = focusNode ?? FocusNode(debugLabel: 'GravizChartBox'),
      viewLayoutObs = ValueObs(ChartLayoutData(chartSize: Size.zero, canvasSize: Size.zero, canvasOffset: Offset.zero)),
      mouseCursorObs = ValueObs(MouseCursor.defer);

  ChartOption? get option => _option;

  Context? get context => _context;

  ComponentBridge get bridge {
    final current = _bridge;
    if (current != null) {
      return current;
    }
    throw StateError('ChartController has not been attached to a Chart.');
  }

  bool get isDisposed => _disposed;

  ComponentBridge attach(ChartOption option, GlobalKey rootKey, {GlobalKey? captureKey}) {
    _checkNotDisposed();
    _option = option;
    _captureKey = captureKey;
    final current = _bridge;
    if (current != null) {
      current.rootKey = rootKey;
      return current;
    }
    return _bridge = ComponentBridge(
      rootKey: rootKey,
      viewLayoutObs: viewLayoutObs,
      keyFocusNode: keyFocusNode,
      cursorStyleObs: mouseCursorObs,
    );
  }

  void bindContext(Context context) {
    _checkNotDisposed();
    _context = context;
  }

  void unbindContext(Context context) {
    if (identical(_context, context)) {
      _context = null;
    }
  }

  void setTheme(ChartTheme theme) {
    final option = _option;
    if (option == null || option.theme == theme) {
      return;
    }
    final oldTheme = option.theme;
    option.updateTheme(theme);
    _context?.viewManager.rootView?.themeChange(oldTheme, theme);
  }

  /// 以当前图表启用的 TooltipInteraction 定位，目标未命中时返回 false。
  bool showTooltip(TooltipTarget target) {
    final interactions = _context?.option.interactions.whereType<TooltipInteraction>();
    return interactions?.where((e) => e.enable).firstOrNull?.showTooltip(target) ?? false;
  }

  /// 强制关闭提示框及指示线，包括点击锁定的提示框。
  void hideTooltip() {
    final c = _context;
    if (c == null) return;
    for (final interaction in c.option.interactions.whereType<TooltipInteraction>()) {
      interaction.hideTooltip();
    }
  }

  EventDispatcher? get eventDispatcher => _context?.eventDispatcher;

  EventSubscription? listenerEvent<T extends ChartEvent>(VoidFun1<T> call) {
    return _context?.listenerEvent<T>(call);
  }

  /// Captures the painted Chart, including its visible title, legend and tooltip.
  /// [region] uses Chart-local logical pixels and is intersected with the Chart's bounds.
  /// [pixelRatio] is the number of output pixels per logical pixel, regardless of device density.
  /// Throws [StateError] if the Chart has not finished its first paint or has been detached.
  Future<Uint8List> capturePng({Rect? region, double pixelRatio = 1.0}) =>
      _capture(pixelRatio, (capture) => capture.chart(region));

  /// Crops the painted Chart to the runtime Coord with [coordId]. When [plotOnly]
  /// is true, uses its plot viewport. Visible layers that overlap the region are included.
  Future<Uint8List> captureCoordPng(String coordId, {bool plotOnly = false, double pixelRatio = 1.0}) =>
      _capture(pixelRatio, (capture) => capture.coord(coordId, plotOnly: plotOnly));

  /// Exports just the runtime Mark with [markId], aligned to its Coord's visible plot viewport.
  /// The background is transparent unless [backgroundColor] is specified.
  /// During a keyframe transition, wait for the transition to finish before exporting its Marks.
  Future<Uint8List> captureMarkPng(String markId, {double pixelRatio = 1.0, Color? backgroundColor}) =>
      _capture(pixelRatio, (capture) => capture.mark(markId, backgroundColor: backgroundColor));

  Future<Uint8List> _capture(double pixelRatio, Future<ui.Image> Function(ChartCapture) rasterize) async {
    if (!pixelRatio.isFinite || pixelRatio <= 0) {
      throw ArgumentError.value(pixelRatio, 'pixelRatio', 'Must be finite and positive.');
    }
    _checkNotDisposed();
    final key = _captureKey;
    final context = _context;
    if (key == null || context == null) {
      throw StateError('ChartController is not attached to a Chart.');
    }
    final binding = SchedulerBinding.instance;
    final phase = binding.schedulerPhase;
    final frameInProgress = phase != SchedulerPhase.idle && phase != SchedulerPhase.postFrameCallbacks;
    if (frameInProgress || (binding.framesEnabled && binding.hasScheduledFrame)) {
      await binding.endOfFrame;
    }
    _checkNotDisposed();
    if (!identical(key, _captureKey) || !identical(context, _context)) {
      throw StateError('The Chart changed before capture.');
    }
    final capture = ChartCapture(key, context, pixelRatio);
    final image = await rasterize(capture);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Failed to encode the Chart as PNG.');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _context?.dispose();
    _context = null;
    _bridge?.dispose();
    _bridge = null;
    _captureKey = null;
    viewLayoutObs.dispose();
    mouseCursorObs.dispose();
    if (_ownedByChart) {
      keyFocusNode.dispose();
    }
    _option = null;
  }

  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError('ChartController has been disposed.');
    }
  }
}
