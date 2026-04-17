import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

///负责管理节点、Shape和处理手势导致的样式更新
mixin ElementManagerMix on ViewNode {
  /// 已退出新布局但仍可能参与过渡动画的旧元素
  @protected
  List<MarkElement> pendingDisposals = const [];

  /// 数据源直接提供的节点，按对象标识区分派生元素
  @protected
  Set<LeafElement> sourceElementSet = Set<LeafElement>.identity();

  /// 当前参与绘制的顶点，过渡期间可能包含新旧元素
  @protected
  Set<MarkElement> vertexElementSet = Set<MarkElement>.identity();

  /// 当前参与绘制的边，过渡期间可能包含新旧元素
  @protected
  Set<MarkElement> edgeElementSet = Set<MarkElement>.identity();

  @protected
  ElementStore? _elementStore;

  ElementStore get elementStore {
    _elementStore ??= createElementStore();
    return _elementStore!;
  }

  ElementStore createElementStore() => RTreeStore();

  @override
  void dispose() {
    clearNodeSet();
    pendingDisposals = const [];
    sourceElementSet.clear();
    vertexElementSet.clear();
    edgeElementSet.clear();
    super.dispose();
  }

  void setNodeSet(Iterable<Element> newSet) {
    final elements = newSet is List<Element> ? newSet : newSet.toList(growable: false);
    final current = Set<Element>.identity()..addAll(_elementStore?.values() ?? const <Element>[]);
    if (_elementStore != null && current.length == elements.length && current.containsAll(elements)) {
      elementStore.clear();
      elementStore.addAll(elements);
      return;
    }
    clearNodeSet();

    for (final ele in elements) {
      ele.repaintFun = onElementRepaintRequested;
    }
    elementStore.addAll(elements);
  }

  /// 保存顶点和边分类，并通过扩展点更新索引、元素绑定和缓存
  @protected
  void setElementSets({required Iterable<MarkElement> vertices, required Iterable<MarkElement> edges}) {
    vertexElementSet = Set<MarkElement>.identity()..addAll(vertices);
    edgeElementSet = Set<MarkElement>.identity()..addAll(edges);
    setNodeSet(vertexElementSet.followedBy(edgeElementSet));
  }

  /// 释放退出元素，保留当前绘制集合仍在复用的布局属性
  @protected
  void finishPendingDisposals() {
    final pending = pendingDisposals;
    if (pending.isEmpty) return;
    pendingDisposals = const [];
    disposeElements(pending, protectedElements: vertexElementSet.followedBy(edgeElementSet));
  }

  /// 按对象标识去重释放元素，共享布局属性先解除引用
  @protected
  void disposeElements(Iterable<MarkElement> elements, {Iterable<MarkElement> protectedElements = const []}) {
    final protectedAttrs = Set<LayoutAttr>.identity();
    for (final element in protectedElements) {
      final attr = element.attr;
      if (attr != null) protectedAttrs.add(attr);
    }
    final disposed = Set<MarkElement>.identity();
    for (final element in elements) {
      if (!disposed.add(element)) continue;
      final attr = element.attr;
      if (attr != null && protectedAttrs.contains(attr)) element.detachAttr();
      element.dispose();
    }
  }

  void onElementRepaintRequested(Element element);

  void clearNodeSet() {
    if (_elementStore == null) {
      return;
    }
    for (var e in elementStore.values()) {
      e.repaintFun = null;
    }
    _elementStore?.clear();
    _elementStore = null;
  }

  Boundary getElementBound(Element node) => node.boundary;

  /// 供视口查询使用的内容坐标范围，MarkView 重写为 visibleContentBox
  @protected
  Rect get viewportSearchRect => selfScrollBox;

  Element? hitTestElement(Offset offset) {
    if (!isInteractive) return null;
    final rect = Rect.fromCircle(center: offset, radius: 4);
    // 命中测试直接走无缓存 search，避免冲刷渲染阶段使用的 _searchCache
    final result = elementStore.search(rect);
    if (result.length > 1) {
      result.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    }
    for (var i = result.length - 1; i >= 0; i--) {
      final node = result[i];
      if (node.contains(offset)) {
        return node;
      }
    }
    return null;
  }

  List<Element> hitTestElements(Offset localPosition) {
    if (!isInteractive) return [];
    final List<Element> resultList = [];
    final rect = Rect.fromCircle(center: localPosition, radius: 4);
    final result = elementStore.search(rect);
    if (result.length > 1) {
      result.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    }
    for (var i = result.length - 1; i >= 0; i--) {
      final node = result[i];
      if (node.contains(localPosition)) {
        resultList.add(node);
      }
    }
    return resultList;
  }

  List<Element> searchElementsInViewport() {
    if (!isInteractive) return [];
    return elementStore.searchSorted(viewportSearchRect);
  }

  Comparator<Element>? nodeGroupOrderComparator() => null;

  Iterable<Element> getAllElements() => elementStore.values();
}
