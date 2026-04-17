import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

@internal
final class ChartCaptureBoundary extends RepaintBoundary {
  const ChartCaptureBoundary({required super.key, required super.child});

  @override
  RenderRepaintBoundary createRenderObject(BuildContext context) => _RenderChartCaptureBoundary();
}

final class _RenderChartCaptureBoundary extends RenderRepaintBoundary {
  OffsetLayer? get captureLayer {
    final current = layer;
    return current is OffsetLayer && current.attached ? current : null;
  }
}

@internal
final class ChartCapture {
  final _RenderChartCaptureBoundary _boundary;
  final OffsetLayer _layer;
  final RenderAdapter _adapter;
  final ViewNode _root;
  final ViewManager _views;
  final double _pixelRatio;

  ChartCapture._(this._boundary, this._layer, this._adapter, this._root, this._views, this._pixelRatio);

  factory ChartCapture(GlobalKey key, Context context, double pixelRatio) {
    final boundary = key.currentContext?.findRenderObject();
    final adapter = context.animScheduler;
    if (boundary is! _RenderChartCaptureBoundary ||
        !boundary.attached ||
        adapter is! RenderAdapter ||
        context.isDisposed) {
      throw StateError('The Chart is not attached.');
    }
    final layer = boundary.captureLayer;
    final root = adapter.paintedRootView;
    if (layer == null || root == null || !boundary.hasSize || boundary.size.isEmpty) {
      throw StateError('The Chart has not finished painting a visible frame.');
    }
    return ChartCapture._(boundary, layer, adapter, root, context.viewManager, pixelRatio);
  }

  Rect get _chartBounds => Offset.zero & _boundary.size;

  Matrix4 get _adapterToChart => _adapter.getTransformTo(_boundary);

  Future<ui.Image> chart(Rect? region) {
    final bounds = region?.intersect(_chartBounds) ?? _chartBounds;
    if (region != null && (!region.isFinite || bounds.isEmpty)) {
      throw ArgumentError.value(region, 'region', 'Must be finite and intersect the Chart with positive area.');
    }
    return _crop(bounds);
  }

  Future<ui.Image> coord(String coordId, {required bool plotOnly}) {
    final view = _views.coordViewById(coordId);
    if (view == null) throw ArgumentError.value(coordId, 'coordId', 'Coord not found.');
    final path = _paintPath(view);
    return _crop(_coordBounds(view, path, plotOnly: plotOnly));
  }

  Future<ui.Image> mark(String markId, {Color? backgroundColor}) async {
    final matches = _views.markViewMap.values.where((view) => view.mark.id == markId).take(2).toList();
    if (matches.isEmpty) throw ArgumentError.value(markId, 'markId', 'Mark not found.');
    if (matches.length > 1) throw ArgumentError.value(markId, 'markId', 'More than one Mark has this ID.');
    final view = matches.single;
    final path = _paintPath(view, exportingMark: true);
    final bounds = _coordBounds(view.coord, path.take(path.length - 1), plotOnly: true);
    final (width, height) = _pixelSize(bounds);

    final recorder = ui.PictureRecorder();
    try {
      final canvas = ui.Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
      if (backgroundColor != null) canvas.drawColor(backgroundColor, BlendMode.src);
      canvas.scale(_pixelRatio);
      canvas.translate(-bounds.left, -bounds.top);
      canvas.transform(_adapterToChart.storage);
      final descendants = path.iterator..moveNext();
      _root.drawCapturePath(Canvas2.capture(canvas), descendants);

      final picture = recorder.endRecording();
      try {
        return await picture.toImage(width, height);
      } finally {
        picture.dispose();
      }
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
    }
  }

  List<RenderNode> _paintPath(RenderNode target, {bool exportingMark = false}) {
    final path = <RenderNode>[];
    RenderNode node = target;
    while (!node.isNodeDisposed && node.hasSize) {
      path.add(node);
      if (identical(node, _root)) return path.reversed.toList();
      final parent = node.parent;
      if (parent is! RenderNode) break;
      if (parent is TimingKeyframeView) {
        if (exportingMark && parent.isTransitioning) {
          throw StateError('Wait for the keyframe transition to finish before capturing its Marks.');
        }
        if (!parent.paintsFrame(node)) break;
      }
      node = parent as RenderNode;
    }
    throw StateError('The capture target is not laid out in the visible Chart.');
  }

  Rect _coordBounds(CoordView view, Iterable<RenderNode> path, {required bool plotOnly}) {
    final transform = _adapterToChart;
    for (final node in path) {
      transform.translateByDouble(node.positionOffset.dx, node.positionOffset.dy, 0, 1);
      final nodeTransform = node.transform;
      if (nodeTransform != null) transform.multiply(nodeTransform);
      if (!identical(node, view)) transform.translateByDouble(-node.scrollX, -node.scrollY, 0, 1);
    }
    final rect = MatrixUtils.transformRect(transform, plotOnly ? view.windowBox : view.selfBox);
    final bounds = rect.intersect(_chartBounds);
    if (!rect.isFinite || rect.isEmpty || bounds.isEmpty) {
      throw StateError('The Coord has no visible capture area.');
    }
    return bounds;
  }

  Future<ui.Image> _crop(Rect bounds) {
    _pixelSize(bounds);
    return _layer.toImage(bounds, pixelRatio: _pixelRatio);
  }

  (int, int) _pixelSize(Rect bounds) {
    final width = bounds.width * _pixelRatio;
    final height = bounds.height * _pixelRatio;
    const maxDimension = 0x7fffffff;
    if (!(width > 0 && height > 0 && width <= maxDimension && height <= maxDimension)) {
      throw ArgumentError.value(_pixelRatio, 'pixelRatio', 'The resulting image dimensions are out of range.');
    }
    return (width.ceil(), height.ceil());
  }
}
