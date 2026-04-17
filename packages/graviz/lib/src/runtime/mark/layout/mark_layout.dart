import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

///Mark的布局策略契约
///负责准备布局运行时并驱动静态或动态布局流程
///RD表示布局原始输入数据类型
///V和E分别表示顶点与边的数据类型
///DR表示本次布局使用的运行时类型
abstract class MarkLayout<RD, V, E, DR extends LayoutRuntime<RD, V, E, LayoutAttr, LayoutAttr>> {
  const MarkLayout();

  ///将Mark数据转换为布局算法需要的数据
  ///普通Mark默认直接使用DataProvider的数据
  RD resolveData(Mark<V> mark, List<V> data) => data as RD;

  ///根据当前数据和渲染节点创建布局运行时
  ///oldDR可用于复用上一轮的布局属性或算法状态
  DR invert(
    Context context,
    Mark mark,
    RD data,
    List<LeafElement> nodeList,
    DR? oldDR,
  );

  ///执行布局并通过refresher提交图形和重绘更新
  ///布局正常完成后必须调用layoutEnd
  void doLayout(CoreMarkView view, DR dr, LayoutCallback refresher);

  ///确定节点的最终绘制顺序
  void sortElements(MarkView view, List<MarkElement> elements) {
    view.drawSorter().sort(view, elements);
  }

  ///是否为需要持续更新位置的动态布局
  bool get isDynamicLayout;

  void stopLayout() {}

  @mustCallSuper
  void dispose() {
    stopLayout();
  }
}

///根据数据创建布局属性
typedef AttrBuilder<N, NL extends LayoutAttr> = NL Function(N data);

///根据数据节点和原始数据创建布局属性
typedef NodeAttrBuilder<N, NL extends LayoutAttr> = NL Function(LeafElement ele, N data);

///布局算法与CoreMarkView之间的生命周期回调
final class LayoutCallback {
  ///请求视图重绘
  final VoidCallback onRepaint;

  ///通知视图当前布局已经结束
  final VoidCallback onLayoutEnd;

  /// 布局失败时交由视图清理本轮状态
  final void Function(Object error, StackTrace stack)? onLayoutError;

  /// 判断本轮布局是否仍然有效
  final bool Function()? isActive;

  ///根据最新布局属性重新构建Shape和Style
  final FutureOr<void> Function() onRebuildNodesShape;

  ///根据最新布局属性同步Shape的位置
  final FutureOr<void> Function()? onUpdateNodesShapePosition;

  LayoutCallback({
    required this.onRepaint,
    required this.onLayoutEnd,
    required this.onRebuildNodesShape,
    required this.onUpdateNodesShapePosition,
    this.onLayoutError,
    this.isActive,
  });

  bool get active => isActive?.call() ?? true;

  void repaint() => onRepaint();
  void layoutEnd() => onLayoutEnd();
  void layoutError(Object error, StackTrace stack) {
    final handler = onLayoutError;
    if (handler == null) {
      logE(error, stack);
    } else {
      handler(error, stack);
    }
  }

  FutureOr<void> rebuildShapes() => onRebuildNodesShape();
  FutureOr<void> updateShapesPosition() => onUpdateNodesShapePosition?.call();
}
