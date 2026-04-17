import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

///静态布局：只进行一次布局，完成后统一更新节点样式/形状并结束布局
mixin StaticLayoutMixin<RD, V, E, DR extends LayoutRuntime<RD, V, E, LayoutAttr, LayoutAttr>>
    on MarkLayout<RD, V, E, DR> {
  @override
  @nonVirtual
  void doLayout(CoreMarkView view, DR dr, LayoutCallback refresher) {
    // 静态布局开始前停止上一轮可能遗留的任务
    stopLayout();
    // 几何计算完成后统一异步构建Shape和Style
    unawaited(() async {
      try {
        if (!refresher.active) return;
        final result = onLayout(view, dr, refresher);
        if (result is Future<void>) await result;
        if (!refresher.active) return;
        await refresher.rebuildShapes();
        if (refresher.active) refresher.layoutEnd();
      } catch (e, s) {
        refresher.layoutError(e, s);
      }
    }());
  }

  ///执行一次完整的几何布局计算
  FutureOr<void> onLayout(CoreMarkView view, DR dr, LayoutCallback callback);

  @override
  bool get isDynamicLayout => false;
}

///普通Mark的静态布局策略基类
///默认直接使用数据源创建的LeafElement
///子类可以通过createElements生成组合元素
abstract class StaticMarkLayout extends MarkLayout<List<Object?>, Object?, Object?, MarkLayoutRuntime>
    with StaticLayoutMixin<List<Object?>, Object?, Object?, MarkLayoutRuntime> {
  const StaticMarkLayout();

  @override
  MarkLayoutRuntime invert(
    Context context,
    Mark mark,
    List<Object?> data,
    List<LeafElement> nodeList,
    MarkLayoutRuntime? oldDR,
  ) {
    final vertices = createElements(context, mark, nodeList);
    // 布局算法新生成的元素由MarkLayoutRuntime负责释放
    final sourceSet = Set<LeafElement>.identity()..addAll(nodeList);
    final ownedElements = <MarkElement>[
      for (final element in vertices)
        if (!sourceSet.contains(element)) element,
    ];
    return MarkLayoutRuntime(
      mark: mark,
      context: context,
      data: data,
      sourceElementList: nodeList,
      vertexElementList: vertices,
      ownedElementList: ownedElements,
    );
  }

  ///创建本次布局实际使用的顶点元素
  ///返回数据源节点以外的元素时运行时会接管其所有权
  @protected
  List<MarkElement> createElements(Context context, Mark mark, List<LeafElement> source) {
    return List<MarkElement>.from(source);
  }

  @nonVirtual
  @override
  void onLayout(CoreMarkView view, MarkLayoutRuntime dr, LayoutCallback callback) {
    layout(view, dr.vertexElementList.toList());
  }

  ///计算所有顶点元素的布局属性
  @protected
  void layout(CoreMarkView view, List<MarkElement> elementList);
}
