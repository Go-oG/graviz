import 'dart:async';
import 'dart:collection';

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

import 'core/layout.dart';
import 'core/runtime.dart';
import 'graph_mark.dart';

class GraphView<RD, RE>
    extends
        CoreMarkView<
          Graph<RD, RE>,
          Vertex<RD>,
          GraphLayoutRuntime<RD, RE, LayoutAttr, LayoutAttr>,
          GraphMark<RD, RE>
        >
    with VersionMixin {
  GraphView(super.context, super.series);

  late final GraphLayout<RD, RE, LayoutAttr, LayoutAttr> graphLayout =
      mark.transformLayout as GraphLayout<RD, RE, LayoutAttr, LayoutAttr>;

  bool _layoutNoticePending = false;

  @override
  void onLayoutData(
    GraphLayoutRuntime<RD, RE, LayoutAttr, LayoutAttr> data,
    LayoutReason reason,
  ) {
    if (_refreshPending && !identical(_refreshRuntime, data)) {
      _cancelPendingRefresh();
    }
    super.onLayoutData(data, reason);
    if (!_layoutNoticePending) {
      _layoutNoticePending = true;
      scheduleMicrotask(_flushLayoutNotice);
    }
  }

  void _flushLayoutNotice() {
    _layoutNoticePending = false;
    if (!isDisposed) updateVersion();
  }

  void _applyPinIfNeeded(MarkElement node) {
    final runtime = renderData;
    if (runtime == null || !graphLayout.hasNodePins(runtime)) return;
    if (node is! LeafElement) return;
    final origin = node.datum.origin;
    if (origin is Vertex<RD>) {
      graphLayout.applyNodePin(this, runtime, origin);
    }
  }

  @override
  FutureOr<void> updateNodeShape(MarkElement node) {
    _applyPinIfNeeded(node);
    return super.updateNodeShape(node);
  }

  @override
  FutureOr<void> updateNodePosition(MarkElement node) {
    _applyPinIfNeeded(node);
    return super.updateNodePosition(node);
  }

  @override
  void dispose() {
    if (isDisposed) return;
    _layoutNoticePending = false;
    _cancelPendingRefresh();
    super.dispose();
    updateVersion();
    disposeVersion();
  }

  bool _refreshRunning = false;
  bool _refreshPending = false;
  bool _refreshMicrotaskScheduled = false;
  int? _refreshFrame;
  Completer<void>? _refreshCompleter;
  bool _refreshAll = false;
  Vertex<RD>? _singleMovedNode;
  final Set<Vertex<RD>> _movedNodes = {};
  GraphLayoutRuntime<RD, RE, LayoutAttr, LayoutAttr>? _refreshRuntime;
  late final FrameCallback _onRefreshFrameCallback = _onRefreshFrame;

  void _clearPendingDirtyNodes() {
    _refreshAll = false;
    _singleMovedNode = null;
    if (_movedNodes.isNotEmpty) _movedNodes.clear();
  }

  void _cancelPendingRefresh() {
    final scheduled = _refreshFrame;
    if (scheduled != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(scheduled);
    }
    _refreshFrame = null;
    _refreshPending = false;
    _clearPendingDirtyNodes();
    _refreshRuntime = null;
    final completer = _refreshCompleter;
    _refreshCompleter = null;
    completer?.complete();
  }

  /// 每个显示帧仅提交一次位置更新，静态拖拽只更新节点及关联边；无等待需求时避免分配 Completer
  void scheduleRefreshNodePositions({Vertex<RD>? node}) {
    final runtime = renderData;
    if (isDisposed || runtime == null) return;
    if (_refreshRuntime != null && !identical(_refreshRuntime, runtime)) {
      _clearPendingDirtyNodes();
    }
    _refreshRuntime = runtime;
    _refreshPending = true;
    if (node == null) {
      _refreshAll = true;
      _singleMovedNode = null;
      if (_movedNodes.isNotEmpty) _movedNodes.clear();
    } else if (!_refreshAll) {
      if (_movedNodes.isNotEmpty) {
        _movedNodes.add(node);
      } else if (_singleMovedNode == null) {
        _singleMovedNode = node;
      } else if (!identical(_singleMovedNode, node) &&
          _singleMovedNode != node) {
        _movedNodes.add(_singleMovedNode!);
        _movedNodes.add(node);
        _singleMovedNode = null;
      }
    }
    _scheduleRefresh();
  }

  /// 每个显示帧仅提交一次位置更新，静态拖拽只更新节点及关联边
  Future<void> refreshNodePositions({Vertex<RD>? node}) {
    if (isDisposed || renderData == null) return Future<void>.value();
    scheduleRefreshNodePositions(node: node);
    return (_refreshCompleter ??= Completer<void>()).future;
  }

  void _scheduleRefresh() {
    if (_refreshFrame != null ||
        _refreshMicrotaskScheduled ||
        _refreshRunning) {
      return;
    }
    final scheduler = SchedulerBinding.instance;
    final phase = scheduler.schedulerPhase;
    if (phase == SchedulerPhase.transientCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      // 合并当前动画阶段的更新，在本帧绘制前提交几何结果
      _refreshMicrotaskScheduled = true;
      scheduleMicrotask(_flushRefresh);
    } else {
      _refreshFrame = scheduler.scheduleFrameCallback(_onRefreshFrameCallback);
    }
  }

  void _onRefreshFrame(Duration _) {
    _refreshFrame = null;
    if (isDisposed ||
        !_refreshPending ||
        _refreshRunning ||
        _refreshMicrotaskScheduled) {
      return;
    }
    // 统一在当前帧的 midFrameMicrotasks 提交，合并同帧内指针拖拽与动画 Ticker 更新
    _refreshMicrotaskScheduled = true;
    scheduleMicrotask(_flushRefresh);
  }

  void _flushRefresh() {
    _refreshMicrotaskScheduled = false;
    if (isDisposed || !_refreshPending) return;
    _refreshFrame = null;
    _refreshRunning = true;
    _refreshPending = false;
    final completer = _refreshCompleter;
    _refreshCompleter = null;
    final targetRuntime = _refreshRuntime;
    _refreshRuntime = null;
    final all = _refreshAll;
    final singleNode = _singleMovedNode;
    final moved = _movedNodes.isEmpty
        ? null
        : _movedNodes.toList(growable: false);
    _clearPendingDirtyNodes();

    final runtime = renderData;
    if (runtime == null ||
        (targetRuntime != null && !identical(runtime, targetRuntime))) {
      _finishRefresh(runtime, completer, shouldRepaint: false);
      return;
    }

    final drawEdge = mark.drawEdge;
    List<LeafElement>? updatedNodes;
    List<MarkElement>? updatedEdges;
    if (all) {
      if (!drawEdge) {
        updatedNodes = runtime.vertexElementList.toList(growable: false);
        updatedEdges = const [];
      }
    } else if (singleNode != null) {
      final ele = runtime.element(singleNode);
      if (ele != null) {
        updatedNodes = [ele];
        updatedEdges = drawEdge ? runtime.incidentEdges(singleNode) : const [];
      } else {
        updatedNodes = const [];
        updatedEdges = const [];
      }
    } else if (moved != null) {
      final nodes = <LeafElement>[];
      final validVertices = drawEdge ? <Vertex<RD>>[] : null;
      for (final v in moved) {
        final ele = runtime.element(v);
        if (ele != null) {
          nodes.add(ele);
          validVertices?.add(v);
        }
      }
      updatedNodes = nodes;
      if (!drawEdge || validVertices!.isEmpty) {
        updatedEdges = const [];
      } else if (validVertices.length == 1) {
        updatedEdges = runtime.incidentEdges(validVertices.first);
      } else {
        final edgeSet = HashSet<MarkElement>.identity();
        for (final v in validVertices) {
          edgeSet.addAll(runtime.incidentEdges(v));
        }
        updatedEdges = edgeSet.toList(growable: false);
      }
    } else {
      updatedNodes = const [];
      updatedEdges = const [];
    }

    if (updatedNodes != null &&
        updatedEdges != null &&
        updatedNodes.isEmpty &&
        updatedEdges.isEmpty) {
      _finishRefresh(runtime, completer, shouldRepaint: false);
      return;
    }

    try {
      onUpdateShapePosition(nodes: updatedNodes, edges: updatedEdges).then(
        (_) => _finishRefresh(runtime, completer, shouldRepaint: true),
        onError: (Object error, StackTrace stack) =>
            _finishRefreshWithError(completer, error, stack),
      );
    } catch (error, stack) {
      _finishRefreshWithError(completer, error, stack);
    }
  }

  void _finishRefresh(
    GraphLayoutRuntime<RD, RE, LayoutAttr, LayoutAttr>? runtime,
    Completer<void>? completer, {
    required bool shouldRepaint,
  }) {
    if (shouldRepaint &&
        !isDisposed &&
        runtime != null &&
        identical(runtime, renderData)) {
      repaint();
    }
    _refreshRunning = false;
    if (!isDisposed && _refreshPending) _scheduleRefresh();
    completer?.complete();
  }

  void _finishRefreshWithError(
    Completer<void>? completer,
    Object error,
    StackTrace stack,
  ) {
    _refreshRunning = false;
    if (!isDisposed && _refreshPending) _scheduleRefresh();
    if (completer != null) {
      completer.completeError(error, stack);
    } else {
      Zone.current.handleUncaughtError(error, stack);
    }
  }

  @override
  bool get drawsEdgeLabels => mark.drawEdge && mark.label != null;

  @override
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) {
    if (!mark.drawEdge) {
      return PaintResult.none;
    }
    return super.onDrawEdges(canvas, viewPort);
  }
}
