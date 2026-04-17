import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' hide LayoutCallback;
import 'package:graviz/graviz.dart';
import 'package:graviz/src/runtime/key_frame/key_frame_mixin.dart';

/// 所有 Mark 视图的基础实现，[G] 表示当前视图绑定的 Mark 类型
///
/// 提供编码、坐标转换、元素管理、标签同步和基础绘制能力
/// 元素几何和局部重绘范围使用内容坐标，通过所属坐标视图转换到视口坐标
abstract class MarkView<G extends Mark> extends ViewNode
    with EncodeMixin, ScaleEventMixin, ElementManagerMix, DisposerMixin, KeyFrameMixin {
  MarkView(super.context, this.mark);

  /// 当前视图对应的 Mark 配置，包含数据、编码、样式和布局策略
  final G mark;

  /// 替换元素集合及其重绘绑定，并通知关键帧缓存重新检查视觉状态
  @override
  void setNodeSet(Iterable<Element> newSet) {
    super.setNodeSet(newSet);
    notifyKeyframeChanged();
  }

  /// 元素集合释放或替换时取消尚未完成的样式刷新
  @override
  void clearNodeSet() {
    incrementPaintVersion();
    super.clearNodeSet();
  }

  @override
  void onCreated() {
    super.onCreated();
    final coord = this.coord;
    addDispose(coord.viewport.listen(onViewportChanged, Priority.normal));
    addDispose(context.actionDispatcher.addHandler(ElementActionHandler(this)));
  }

  @override
  void dispose() {
    inAnimation = false;
    super.dispose();
  }

  /// 直接使用父级传入的测量尺寸作为 Mark 视图尺寸
  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    return Size(widthSpec.size, heightSpec.size);
  }

  /// 配置背景颜色时，在按滚动偏移修正后的视图矩形内绘制背景
  @override
  void onDrawBackground(Canvas2 canvas) {
    Color? color = mark.backgroundColor;
    if (color != null) {
      final paint = PaintCacher.colorPaint;
      paint.color = color;
      canvas.drawRect(selfScrollBox, paint);
    }
  }

  /// 通过坐标视图应用内容变换，再绘制 Mark 内容
  @override
  void onDraw(Canvas2 canvas) {
    coord.paintContent(canvas, () => onDrawContent(canvas));
  }

  /// 使用当前可见内容范围绘制元素，供缓存机制或子类替换内容绘制流程
  @protected
  void onDrawContent(Canvas2 canvas) {
    final viewport = RectBoundary.fromRect(visibleContentBox);
    onDrawElements(canvas, viewport);
  }

  /// 普通视口和瓦片共用的绘制入口，先绘制边再绘制顶点
  /// 任一阶段绘制了元素即返回 [PaintResult.painted]
  PaintResult onDrawElements(Canvas2 canvas, Boundary viewport) {
    final edges = onDrawEdges(canvas, viewport);
    final nodes = onDrawNodes(canvas, viewport);
    return edges == PaintResult.painted || nodes == PaintResult.painted ? PaintResult.painted : PaintResult.none;
  }

  /// 当前视口在内容坐标系下的可见矩形
  Rect get visibleContentBox => coord.visibleContentRect;

  @override
  Rect get viewportSearchRect => visibleContentBox;

  /// 查询指定内容视口内的元素并按绘制顺序绘制，查询为空时返回未绘制状态
  PaintResult onDrawNodes(Canvas2 canvas, Boundary viewPort) {
    final list = elementStore.searchSorted(viewPort.asRect);
    if (list.isEmpty) {
      return PaintResult.none;
    }
    for (var node in list) {
      node.draw(canvas, viewPort);
    }
    return PaintResult.painted;
  }

  /// 边元素的绘制扩展点，基类不绘制边并返回未绘制状态
  PaintResult onDrawEdges(Canvas2 canvas, Boundary viewPort) {
    return PaintResult.none;
  }

  /// 使用当前 Mark 的虚线和线型配置同步元素形状，支持同步或异步完成
  FutureOr<void> updateNodeShape(MarkElement node) {
    return node.syncShape(this, dash: mark.dash, lineStyle: mark.lineStyle);
  }

  /// 并行同步多个元素的形状，并等待所有形状更新完成
  Future<void> updateNodesShape(Iterable<MarkElement> element) async {
    await Future.wait([for (final e in element) Future.sync(() => updateNodeShape(e))]);
  }

  /// 根据元素所属 Mark 的标签配置更新单个元素标签，并通知关键帧变更
  void syncElementLabel(MarkElement node) {
    LabelHelper.updateLabel(node);
    notifyKeyframeChanged();
  }

  /// 根据标签选择器和标签变换批量同步元素标签，并通知关键帧变更
  void syncElementLabels(Iterable<MarkElement>? nodeList) {
    LabelHelper.updateLabels(this, nodeList);
    notifyKeyframeChanged();
  }

  /// 元素请求重绘时先更新空间索引，再重绘变化前后的绘制范围
  @override
  void onElementRepaintRequested(Element element) {
    final oldBounds = element is MarkElement ? elementStore.getBounds(element) : null;
    elementStore.update(element);
    final bounds = element is MarkElement ? element.paintBounds : element.boundary.asRect;
    repaint(dirty: [?oldBounds, bounds]);
  }

  /// 将基类已登记的内容脏区转换为视口坐标，再传播给父视图
  @override
  void repaintParent(List<Rect>? dirty) {
    if (dirty == null) {
      super.repaintParent(null);
      return;
    }
    final transformed = <Rect>[];
    for (final rect in dirty) {
      final viewRect = coord.transformContentDirtyRect(rect);
      if (!viewRect.isEmpty) {
        transformed.add(viewRect);
      }
    }
    if (transformed.isNotEmpty) {
      super.repaintParent(transformed);
    }
  }

  /// 主题变化时刷新全部 Mark 元素的样式，再通知关键帧变更并请求重绘
  @override
  void onThemeChange(ChartTheme oldTheme, ChartTheme newTheme) {
    unawaited(_refreshElementStyles());
  }

  /// 同步本轮元素的样式和标签，再更新空间索引并统一通知
  Future<void> _refreshElementStyles() async {
    if (isDisposed) return;

    final version = incrementPaintVersion();
    final store = elementStore;
    final elements = getAllElements().whereType<MarkElement>().toList();
    bool isCurrent() => !isDisposed && version == paintVersion;
    try {
      for (final element in elements) {
        final result = element.syncStyle();
        if (result is Future<void>) await result;
        if (!isCurrent()) return;
      }
    } catch (error, stack) {
      logE(error, stack);
    }
    if (!isCurrent()) return;
    batchKeyframeChanges(() {
      syncElementLabels(elements);
      for (final element in elements) {
        store.update(element);
      }
      notifyKeyframeChanged();
    });
    repaint();
  }

  /// 响应当前 Mark 的比例尺变化，视图尚无尺寸或事件属于其他 Mark 时忽略
  /// 位置维度变化时标记待布局，样式或透明度维度变化时同步样式并重绘
  @override
  void onScaleChanged(ScaleChangeEvent e) {
    if (!hasSize || isDisposed || !identical(mark, e.mark)) return;
    if (e.encoder.dim.isPosDim) {
      markSelfDirtyLayout(LayoutReason.dataChange);
    } else if (e.encoder.dim == Dim.style || e.encoder.dim == Dim.opacity) {
      unawaited(_refreshElementStyles());
    }
  }

  /// 坐标视口变化的回调，由子类决定是否重新布局、更新标签或缓存
  void onViewportChanged(CoordViewportEvent e) {}

  /// 将本地坐标转换为全局坐标
  /// [includeScroll] 为 true 时将输入视为内容坐标，并先应用坐标视图的内容变换
  @override
  Offset localToGlobal(Offset point, {required bool includeScroll}) {
    if (!includeScroll) {
      return super.localToGlobal(point, includeScroll: false);
    }
    final viewPoint = coord.contentToView(point);
    return super.localToGlobal(viewPoint, includeScroll: false);
  }

  /// 将全局坐标转换为本地坐标
  /// [includeScroll] 为 true 时进一步逆变换为内容坐标，否则返回视图本地坐标
  @override
  Offset globalToLocal(Offset point, {required bool includeScroll}) {
    final viewPoint = super.globalToLocal(point, includeScroll: false);
    if (!includeScroll) {
      return viewPoint;
    }
    return coord.viewToContent(viewPoint);
  }

  /// 使用横纵轴比例尺绑定将归一化坐标转换为像素位置
  /// 缺少任一轴绑定时记录警告并返回原点
  Offset convert(Normalized x, Normalized y) {
    final position = positionOf(x, y);
    if (position != null) return position;
    logW('无法获取坐标维度Encoder xEncoder:$xBinding yEncoder:$yBinding');
    return Offset.zero;
  }

  /// Mark 启用裁剪时使用坐标视图的内容裁剪范围，否则不提供裁剪器
  @override
  Clipper? get clipper => mark.clip ? RectClipper(coord.contentClipRect) : null;

  /// 当前 Mark 所属的坐标视图，要求父节点为 [CoordView]
  CoordView get coord => parent as CoordView;

  /// 返回默认绘制顺序策略，子类可覆盖以提供自定义排序
  DrawSorter drawSorter() => const DefaultDrawSorter();

  /// 当前 Mark 的横轴编码器，未配置时为空
  /// 变换型 Mark 使用空的横轴编码器，其余 Mark 沿用已配置的横轴编码器
  Encoder? get xEncoder => mark is TransformMark ? const NoneEncoder(dim: Dim.x) : encoderOf(mark, Dim.x);

  /// 当前 Mark 在坐标视图中的横轴比例尺绑定，未建立绑定时为空
  ScaleBinding? get xBinding => coord.scaleBindingOf(mark, Dim.x);

  /// 变换型 Mark 使用空的纵轴编码器，其余 Mark 沿用已配置的纵轴编码器
  Encoder? get yEncoder => mark is TransformMark ? const NoneEncoder(dim: Dim.y) : encoderOf(mark, Dim.y);

  /// 当前 Mark 在坐标视图中的纵轴比例尺绑定，未建立绑定时为空
  ScaleBinding? get yBinding => coord.scaleBindingOf(mark, Dim.y);

  /// 将横纵轴归一化值转换为像素位置，任一值或轴绑定缺失时返回空值
  Offset? positionOf(Normalized? xValue, Normalized? yValue) {
    final xb = xBinding;
    final yb = yBinding;
    if (xb == null || yb == null || xValue == null || yValue == null) {
      return null;
    }
    return coord.pixelPosOf(xb, xValue, yb, yValue);
  }

  /// 按 [isX] 选择横轴或纵轴，将归一化值转换为像素位置
  /// 输入值或对应轴绑定缺失时返回空值
  double? pixelOf(Normalized? value, {required bool isX}) {
    final binding = isX ? xBinding : yBinding;
    if (binding == null || value == null) {
      return null;
    }
    return coord.pixelOf(binding, value);
  }

}

/// 元素绘制顺序策略，通过原地排序确定元素的前后绘制关系
abstract class DrawSorter {
  const DrawSorter();

  /// 根据视图和元素属性原地调整 [list] 的顺序
  void sort(MarkView view, List<MarkElement> list);
}

/// 默认绘制顺序策略，非数据节点先绘制，数据节点后绘制
/// 同类元素按已有的绘制顺序值排序
class DefaultDrawSorter extends DrawSorter {
  const DefaultDrawSorter();

  /// 先按是否为数据节点分组，再按各元素已有的绘制顺序升序排列
  @override
  void sort(MarkView<Mark<dynamic>> view, List<MarkElement> list) {
    list.sort((a, b) {
      int ac = a is LeafElement ? 1 : 0;
      int bc = b is LeafElement ? 1 : 0;
      int c = ac.compareTo(bc);
      if (c != 0) {
        return c;
      }
      return a.drawOrder.compareTo(b.drawOrder);
    });
  }
}

/// 保留数据节点并展开组合元素中的数据节点，忽略其他类型的元素
/// 返回顺序与输入及组合内部的顺序一致，不对重复节点去重
List<LeafElement> collectLeafElements(List<MarkElement> list) {
  List<LeafElement> resultList = [];
  for (var e in list) {
    if (e is LeafElement) {
      resultList.add(e);
      continue;
    }
    if (e is ElementGroup) {
      resultList.addAll(e.elementList);
    }
  }
  return resultList;
}
