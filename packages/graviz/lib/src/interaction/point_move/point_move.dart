import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:graviz/graviz.dart';


/// 通过拖动图元或折线、面积图的顶点编辑原始数据，共享数据源的视图会一起重排
///
/// 默认按布局时的比例尺反推连续数值轴的值，可用 [axis] 限定一个数据轴
/// 对于直接读取的 Map 数值字段，替换数据源中的行，Record 等不可变对象保留原值，
/// 通过 [DataProvider.encodedValue] 读取编辑后的字段
/// 拖动期间只在附加层预览，松手时提交一次并按新数据扩展数值轴，取消时丢弃预览
///
/// ```dart
/// ChartOption(
///   marks: [line],
///   interactions: [
///     PointDragEditInteraction(
///       marks: [line],
///       axis: AxisDim.y,
///       autoHandles: true,
///       lineStyle: const PaintStyle.stroke(strokeColor: Color(0xff2563eb), strokeWidth: 1.5),
///       dash: const [6, 3],
///     ),
///   ],
/// );
/// ```
///
/// 百分比堆叠和饼图按比例分配剩余值
/// 拖动时为选中部分和剩余部分各保留至少 1%（饼图为 0.1%），原占比更小时以原值为下限
/// 特殊布局可用 [updateByDelta] 自行将内容坐标位移映射到数据行
class PointDragEditInteraction<D> extends Interaction {
  /// 为空时在所有数据类型匹配的视图中从上向下查找
  final List<Mark<D>> marks;

  /// 限定数据轴，不受转置影响
  /// 默认允许拖动所有连续数值轴
  final AxisDim? axis;

  /// 与主图层共享数据源的手柄图层，悬停时，折线和面积图显示整组手柄，
  /// 柱形图和饼图显示当前分段的手柄，手柄的 opacity 编码指定初始显示状态
  final PointMark<D>? handles;

  /// 在预览层绘制悬停手柄，不需要额外的 PointMark 或 opacity 编码
  /// 路径显示同组顶点，柱形和饼图显示可拖动的分界 显式 [handles] 优先
  final bool autoHandles;

  /// 自动手柄首次显示时匹配的数据行 路径会显示该行所属系列的所有顶点
  final bool Function(D row)? initialHandle;

  /// 离开图元和拖拽时保留上一次聚焦的手柄，重排后跟随数据
  final bool keepHandles;

  /// 自动手柄的直径和样式，未设置时沿用拖拽预览的 pointSize 和 shapeStyle
  final double? handleSize;
  final PaintStyle Function(D row)? handleStyle;

  /// 普通数值轴的原始值范围，百分比堆叠和饼图由同组总量限定范围
  final double minValue;
  final double maxValue;

  /// 可选的自定义行构造函数，指定后只编辑提供了函数的轴，函数应返回新行
  final D Function(D row, double value)? updateX;
  final D Function(D row, double value)? updateY;

  /// 从按下时的原始行和累计位移计算新行，与 [updateX]、[updateY] 互斥
  final D Function(D row, Datum datum, Offset delta)? updateByDelta;

  /// 限定哪些数据点可以起手拖拽
  final bool Function(Datum datum)? canMove;

  /// 点和路径顶点的命中半径，单位为屏幕逻辑像素
  final double hitRadius;

  /// 附加层数值的小数位数，不影响写回精度
  final int precision;

  final PaintStyle lineStyle;
  final PaintStyle shapeStyle;

  /// 辅助线的线段和间隔长度，空列表绘制实线
  final List<double> dash;

  /// 拖拽点的图形
  final ShapeSpec shape;

  /// 拖拽点的图形边长，不含描边，不影响 [hitRadius]
  final double pointSize;

  /// 预览数值的文本样式
  final fw.TextStyle labelStyle;

  PointDragEditInteraction({
    this.precision = 2,
    List<double> dash = const [3, 4],
    this.lineStyle = const PaintStyle.stroke(
      strokeColor: Color(0xff808897),
      strokeWidth: 1,
    ),
    this.shapeStyle = const PaintStyle(
      fillColor: Color(0xffffffff),
      strokeColor: Color(0xff52647e),
      strokeWidth: 2,
    ),
    this.shape = ShapeSpec.circle,
    this.pointSize = 10,
    this.labelStyle = const fw.TextStyle(
      inherit: false,
      fontSize: 12,
      color: Color(0xff384354),
      fontWeight: fw.FontWeight.w600,
      shadows: [fw.Shadow(color: Color(0xffffffff), blurRadius: 3)],
    ),
    this.marks = const [],
    this.axis,
    this.handles,
    this.autoHandles = false,
    this.initialHandle,
    this.keepHandles = false,
    this.handleSize,
    this.handleStyle,
    this.minValue = double.negativeInfinity,
    this.maxValue = double.infinity,
    this.updateX,
    this.updateY,
    this.updateByDelta,
    this.canMove,
    this.hitRadius = 9,
    super.enable,
    super.priority,
  }) : dash = List.unmodifiable(dash),
       assert(dash.every((v) => v.isFinite && v > 0)),
       assert(handleSize == null || (handleSize.isFinite && handleSize > 0)),
       assert(pointSize.isFinite && pointSize > 0),
       assert(
         updateByDelta == null || (updateX == null && updateY == null && axis == null),
         'updateByDelta 自行处理位移，不能与轴配置同时使用',
       ),
       assert(minValue <= maxValue),
       assert(precision >= 0 && precision <= 20),
       assert(hitRadius.isFinite && hitRadius >= 0),
       super(events: const [TriggerEvent.point]);

  PointDrag<D>? _drag;
  MouseCursor? _previousCursor;
  final _preview = fw.ValueNotifier<PointMoveFrame?>(null);

  final _markers = fw.ValueNotifier<List<InteractionMarker>>(const []);
  final _handleTargets = <(MarkView, LeafElement)>[];
  Offset? _hover;
  (Mark, int)? _focusRow;
  int? _handleRevision;
  bool _initialPending = false;
  bool get _automatic => autoHandles && handles == null;

  @override
  OverlayWidget buildOverlay(ChartOption option, ChartController controller) {
    final preview = PointMoveOverlay(_preview, this);
    if (!_automatic) return OverlayWidget(widget: preview, level: Priority.high);
    return OverlayWidget(
      level: Priority.high,
      widget: fw.ValueListenableBuilder(
        valueListenable: _markers,
        child: preview,
        builder: (_, markers, child) => fw.CustomPaint(
          painter: markers.isEmpty ? null : MarkerPainter(markers),
          child: child,
        ),
      ),
    );
  }

  @override
  void onInit(Context context) {
    super.onInit(context);
    if (!_automatic) return;
    _initialPending = initialHandle != null;
    var refresh = false;
    listenAfterRender(
      context,
      () => _refreshHandles(context),
      onAfterLayout: () => refresh = true,
      shouldSchedule: () {
        final layer = _handleTargets.firstOrNull?.$1;
        if (layer != null && (layer.isDisposed || layer.elementStore.revision != _handleRevision)) {
          refresh = true;
        }
        if (!_initialPending && (!refresh || (_focusRow == null && _hover == null))) {
          return false;
        }
        refresh = false;
        return true;
      },
    );
  }

  bool _matchesTargetMark(Mark mark, {bool allowHandle = false}) =>
      mark is Mark<D> && ((allowHandle && identical(mark, handles)) || marks.isEmpty || marks.contains(mark));

  bool _isEditableView(MarkView view, {bool allowHandle = false}) =>
      _matchesTargetMark(view.mark, allowHandle: allowHandle) &&
      (updateByDelta != null || allows(view, AxisDim.x) || allows(view, AxisDim.y));

  ElementGroup? _findPathGroup(MarkView view, {Offset? point, LeafElement? leaf, int? rowIndex}) {
    if (leaf == null && rowIndex == null) {
      if (point == null) return null;
      return view.hitTestElements(view.globalToLocal(point, includeScroll: true)).whereType<ElementGroup>().firstOrNull;
    }
    return view
        .getAllElements()
        .whereType<ElementGroup>()
        .where(
          (g) => g.elementList.any(
            (e) => leaf != null ? identical(e, leaf) : e.datum.rowData.index == rowIndex,
          ),
        )
        .firstOrNull;
  }

  void _refreshHandles(Context c) {
    final row = _focusRow;
    if (_initialPending || row != null) {
      for (final view in searchAllMarkViews(c).reversed) {
        if (!_matchesTargetMark(view.mark)) continue;
        if (row != null && !identical(row.$1, view.mark)) continue;
        for (final element in view.getAllElements()) {
          for (final leaf in InteractionUtil.leafElementsOf(element)) {
            if (!_eligible(leaf)) continue;
            final matches = row != null ? leaf.datum.rowData.index == row.$2 : initialHandle!(leaf.datum.origin as D);
            if (!matches) continue;
            _focusAutomatic(c, Offset.zero, (view, leaf));
            return;
          }
        }
      }
      _clearMarkers();
      return;
    }
    final point = _hover;
    if (point == null) return;
    _clearMarkers();
    _focusAutomatic(c, point, _hit(c, point));
  }

  void _clearMarkers() {
    _hover = null;
    _focusRow = null;
    _handleRevision = null;
    _handleTargets.clear();
    _markers.value = const [];
  }

  void _focusAutomatic(Context c, Offset point, (MarkView, LeafElement)? hit) {
    final markers = <InteractionMarker>[];
    final targets = <(MarkView, LeafElement)>[];
    final radius = (handleSize ?? pointSize) / 2;
    void add(MarkView view, LeafElement leaf, Offset? center) {
      if (center == null || !center.isFinite || !_eligible(leaf)) return;
      if (!view.globalBox.inflate(radius).contains(center)) return;
      final style = handleStyle?.call(leaf.datum.origin as D) ?? shapeStyle;
      markers.add((center: center, radius: radius, style: style));
      targets.add((view, leaf));
    }

    for (final view in searchAllMarkViews(c).reversed) {
      if (hit != null && !identical(view, hit.$1)) continue;
      if (hit == null && !view.globalBox.contains(point)) continue;
      if (!_isEditableView(view)) continue;
      if (view.mark is PathMark) {
        final group = _findPathGroup(view, point: point, leaf: hit?.$2);
        if (group == null) continue;
        for (final leaf in group.elementList) {
          add(view, leaf, InteractionUtil.leafCenterGlobal(view, leaf));
        }
      } else if (hit != null) {
        var leaf = hit.$2;
        final coord = view.coord;
        if (coord is ThetaCoordView && leaf.attr is NormalizedArcAttr) {
          final slices =
              view
                  .getAllElements()
                  .whereType<LeafElement>()
                  .where((e) => e.attr is NormalizedArcAttr && !e.removed)
                  .toList()
                ..sort(
                  (a, b) => (a.attr as NormalizedArcAttr).endAngle.value.compareTo(
                    (b.attr as NormalizedArcAttr).endAngle.value,
                  ),
                );
          if (slices.length < 2) continue;
          if (identical(leaf, slices.last)) leaf = slices[slices.length - 2];
          final arc = leaf.attr as NormalizedArcAttr;
          add(view, leaf, MoveGuide.pieOuterEdgeGlobal(coord, view, arc, arc.endAngle));
        } else if (leaf.attr is NormalizedRectAttr) {
          final x = PositionPicker.pick(leaf.datum, c.scaleOf(view.mark, Dim.x), isX: true);
          final y = PositionPicker.pick(leaf.datum, c.scaleOf(view.mark, Dim.y), isX: false);
          if (x == null || y == null) continue;
          final edge = view.convert(x, y);
          final center = leaf.boundary.boxCenter;
          final horizontal = coord.visualAxisOf(axis ?? AxisDim.y).isX;
          final local = horizontal ? Offset(edge.dx, center.dy) : Offset(center.dx, edge.dy);
          add(view, leaf, view.localToGlobal(local, includeScroll: true));
        } else {
          add(view, leaf, InteractionUtil.leafCenterGlobal(view, leaf));
        }
      }
      if (markers.isNotEmpty) break;
    }
    if (keepHandles && targets.isEmpty && hit == null) return;
    _initialPending = false;
    _hover = point;
    _handleTargets
      ..clear()
      ..addAll(targets);
    _handleRevision = targets.firstOrNull?.$1.elementStore.revision;
    _focusRow = (keepHandles || initialHandle != null) && targets.isNotEmpty
        ? (targets.first.$1.mark, targets.first.$2.datum.rowData.index)
        : null;
    _markers.value = markers.isEmpty ? const [] : markers;
  }

  // 每次拖拽只构建一次图形 异步图形返回时可能已经结束拖拽或切换了视图
  Future<void> _buildPoint(PointDrag<D> drag) async {
    final desc = ShapeDesc(element: null, boundary: RectBoundary.fromLTWH(0, 0, pointSize, pointSize));
    final result = this.shape.build(drag.view, desc);
    final shape = result is Future<Shape> ? await result : result;
    final frame = _preview.value;
    if (!identical(_drag, drag) || frame == null) {
      shape.dispose();
      return;
    }
    _preview.value = (preview: frame.preview, shape: shape);
  }

  @override
  void dispose() {
    if (isDisposed) return;
    super.dispose();
    _preview.dispose();
    _markers.dispose();
  }

  bool allows(MarkView view, AxisDim direction) {
    if (updateByDelta != null || (axis != null && axis != direction)) return false;
    if (updateX != null || updateY != null) {
      if ((direction.isX ? updateX : updateY) == null) return false;
    }
    final binding = direction.isX ? view.xBinding : view.yBinding;
    return binding != null &&
        binding.encoder is FieldEncoder &&
        view.context.scaleManager.getBy(binding) is ContinuousScale<num, num>;
  }

  @override
  void onPoint(Context c, PointerEvent event) {
    if (!enable || isDisposed) {
      return;
    }

    final drag = _drag;
    if (drag != null) {
      if (drag.pointer != event.pointer) return;
      if (event is PointerCancelEvent || !drag.valid) {
        _finish(c);
        return;
      }
      if (event is PointerMoveEvent || event is PointerUpEvent) {
        // 极角需要逐事件累计，绘制由 Flutter 合并到下一帧
        final change = drag.changeAt(event.localPosition);
        if (event is PointerUpEvent) {
          _finish(c, change: change);
          return;
        }

        if (change.isFinite) {
          final frame = _preview.value;
          if (frame == null) {
            for (final tooltip in c.option.interactions.whereType<TooltipInteraction>()) {
              tooltip.beginPointMove(c);
            }
          }
          _preview.value = (preview: drag.preview(change, precision), shape: frame?.shape);
          if (frame == null) unawaited(_buildPoint(drag));
        }
      }
      return;
    }

    if (event is PointerExitEvent) {
      if (!keepHandles) _clearMarkers();
      _cursor(c, null);
      return;
    }

    if (event is! PointerHoverEvent && (event is! PointerDownEvent || event.buttons & kPrimaryButton == 0)) {
      return;
    }

    final hit = _hit(c, event.localPosition);
    if (_automatic && event is PointerHoverEvent) {
      _focusAutomatic(c, event.localPosition, hit);
    }
    if (handles != null && event is PointerHoverEvent) {
      _focusHandles(c, event.localPosition, hit?.$2.datum);
    }
    if (hit == null) {
      _cursor(c, null);
      return;
    }
    final (view, leaf) = hit;
    if (event is PointerDownEvent) {
      if (!keepHandles) _clearMarkers();
      _drag = PointDrag.begin(this, view, leaf.datum, event);
      if (_drag == null) {
        _cursor(c, null);
        return;
      }
      view.coord.stopAllFling();
    }
    final x = allows(view, AxisDim.x);
    final y = allows(view, AxisDim.y);
    _cursor(
      c,
      x == y || view.coord is BasicPolarView
          ? SystemMouseCursors.move
          : view.coord.visualAxisOf(x ? AxisDim.x : AxisDim.y).isX
          ? SystemMouseCursors.resizeLeftRight
          : SystemMouseCursors.resizeUpDown,
    );
  }

  (MarkView, LeafElement)? _hit(Context c, Offset position) {
    // 可见手柄优先于交界处的相邻图元，外沿可在绘图区外起拖
    if (_handleTargets.isNotEmpty) {
      var distance = hitRadius * hitRadius;
      (MarkView, LeafElement)? nearest;
      for (final (i, marker) in _markers.value.indexed) {
        final d = (position - marker.center).distanceSquared;
        if (d > distance) continue;
        final (view, leaf) = _handleTargets[i];
        if (view.isDisposed || !view.isInteractive || !_eligible(leaf)) continue;
        distance = d;
        nearest = (view, leaf);
      }
      if (nearest != null) return nearest;
    }
    final views = searchMarkViews(c, position);
    final handleView = handles == null ? null : c.viewManager.markViewMap[handles];
    // 堆叠图的手柄正好落在相邻分段的交界处，命中优先级不能依赖视图的注册顺序
    if (handleView != null &&
        handleView.isInteractive &&
        handleView.hasSize &&
        handleView.globalBox.inflate(hitRadius).contains(position)) {
      views.remove(handleView);
      views.add(handleView);
    }

    for (final view in views.reversed) {
      final isHandle = identical(view.mark, handles);
      if (!_isEditableView(view, allowHandle: true)) continue;
      final local = view.globalToLocal(position, includeScroll: true);
      final box = InteractionUtil.globalRectToLocal(
        view,
        Rect.fromCircle(center: position, radius: math.max(1, hitRadius)),
      );
      var best = hitRadius * hitRadius;
      LeafElement? nearest;
      for (final element in view.elementStore.searchSorted(box).reversed) {
        if (element is! MarkElement || element.removed) continue;
        if (element is LeafElement) {
          if (element.shape is EmptyShape || !_eligible(element)) continue;
          if (isHandle && element.datum.opacity == 0 && !marks.any((m) => m is PathMark)) continue;
          if (!isHandle && element.contains(local)) return (view, element);
          if (element.attr is! OffsetLayoutAttr) continue;
          final center = InteractionUtil.leafCenterGlobal(view, element);
          if (center == null) continue;
          final distance = (position - center).distanceSquared;
          if (distance <= best) {
            best = distance;
            nearest = element;
          }
        } else if (element is ElementGroup) {
          // 折线和面积图的叶节点只有布局位置，没有独立的形状
          if (view.xBinding == null || view.yBinding == null) continue;
          for (final leaf in element.elementList) {
            final attr = leaf.attr;
            if (attr is! OffsetLayoutAttr || !attr.hasPosition) continue;
            final center = InteractionUtil.leafCenterGlobal(view, leaf);
            if (center == null) continue;
            final distance = (position - center).distanceSquared;
            if (distance <= best && _eligible(leaf)) {
              best = distance;
              nearest = leaf;
            }
          }
        }
      }
      if (nearest != null) return (view, nearest);
    }
    return null;
  }

  void _focusHandles(Context c, Offset position, Datum? hit) {
    final points = handles!;
    final data = points.dataProvider;
    final opacity = points.encoders.whereType<FieldEncoder<D>>().where((e) => e.dim == Dim.opacity).firstOrNull;
    if (opacity == null || (hit != null && !identical(hit.mark.dataProvider, data))) return;
    final index = hit?.rowData.index;
    final visible = <int>{};
    for (final mark in marks.whereType<PathMark>()) {
      final view = c.viewManager.markViewMap[mark];
      if (view == null || !view.isInteractive || !identical(mark.dataProvider, data)) continue;
      final group = _findPathGroup(view, point: position, rowIndex: index);
      if (group != null) {
        visible.addAll(group.elementList.map((leaf) => leaf.datum.rowData.index));
        break;
      }
    }
    if (visible.isEmpty && index != null) {
      // 最后一片扇区的终边固定，手柄对应它与前一片的分界
      final theta = c.viewManager.markViewMap[points]?.coord is ThetaCoordView;
      visible.add(theta && data.length > 1 ? math.min(index, data.length - 2) : index);
    }
    if (visible.isEmpty) return;
    final changes = <int, double>{};
    for (var i = 0; i < data.length; i++) {
      final alpha = visible.contains(i) ? 1.0 : 0.0;
      if (data.encodedValue(i, opacity) != alpha) changes[i] = alpha;
    }
    if (changes.isEmpty) return;
    data.batch(() {
      changes.forEach((i, alpha) {
        data.setEditsAt(i, {...data.editsAt(i), opacity.editKey: alpha});
      });
    });
  }

  bool _eligible(LeafElement leaf) =>
      !leaf.removed && leaf.datum.rowData.rawData.length == 1 && (canMove?.call(leaf.datum) ?? true);

  void _cursor(Context c, MouseCursor? cursor) {
    final obs = c.controller.mouseCursorObs;
    if (cursor != null) {
      _previousCursor ??= obs.value;
      obs.value = cursor;
    } else if (_previousCursor != null) {
      obs.value = _previousCursor!;
      _previousCursor = null;
    }
  }

  void _finish(Context c, {Offset? change}) {
    final drag = _drag;
    _drag = null;
    _cursor(c, null);
    if (drag == null) {
      return;
    }
    final frame = _preview.value;
    _preview.value = null;
    frame?.shape?.dispose();
    final commit = change != null && change != Offset.zero && change.isFinite && drag.valid;
    if (commit) drag.commit(change);
    if (!commit && (frame == null || !drag.valid || !enable)) {
      return;
    }
    for (final tooltip in c.option.interactions.whereType<TooltipInteraction>()) {
      unawaited(tooltip.endPointMove(c, drag.view, drag.rowIndex, committed: commit));
    }
  }

  @override
  void onDeactivate(Context? context) {
    _clearMarkers();
    if (context != null) {
      _finish(context);
    }
  }
}
