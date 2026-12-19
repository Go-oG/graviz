import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'tree_store.dart';

/// 具备层次结构的视图，缓存静态树在世界坐标中的绘制指令
class TreeView<V> extends BaseTreeView<V, TreeMark<V>> {
  TreeView(super.context, super.mark);

  WorldPictureCache? _worldPictures;
  ElementStore? _lodStore;
  Set<TreeNode<V>>? _lodNodes;
  Map<TreeNode<V>, ui.Rect>? _subtreeBounds;
  int? _lodLevel;
  double _minimumBranchExtent = double.infinity;
  final LinkedHashMap<int, ({Set<TreeNode<V>> nodes, ElementStore? store})>
  _lodCache = LinkedHashMap();
  static const int _maxLodCacheEntries = 6;

  @override
  void setElementSets({
    required Iterable<MarkElement> vertices,
    required Iterable<MarkElement> edges,
  }) {
    // A size change already proves that the prior set cannot be reused.
    // Retire it before the generic manager copies it for an identity comparison.
    if (vertices is List &&
        edges is List &&
        (vertexElementSet.isNotEmpty || edgeElementSet.isNotEmpty) &&
        vertexElementSet.length + edgeElementSet.length !=
            vertices.length + edges.length) {
      clearNodeSet();
    }
    super.setElementSets(vertices: vertices, edges: edges);
  }

  @override
  void setNodeSet(Iterable<Element> newSet) {
    _clearTreeCache();
    super.setNodeSet(newSet);
  }

  void _clearLod() {
    _subtreeBounds = null;
    _lodStore = null;
    _lodNodes = null;
    _lodLevel = null;
    _lodCache.clear();
  }

  void _clearTreeCache() {
    _clearLod();
    _releasePicture();
  }

  double get _scale {
    final scale = coord.contentScale;
    return math.max(scale.dx.abs(), scale.dy.abs());
  }

  Map<TreeNode<V>, ui.Rect> _buildSubtreeBounds(
    TreeLayoutRuntime<V, LayoutAttr, LayoutAttr> data,
  ) {
    final bounds = HashMap<TreeNode<V>, ui.Rect>.identity();
    _minimumBranchExtent = double.infinity;
    final rendered = data.renderNodes;
    data.visitVisibleAfter((node) {
      final self = data.element(node)?.paintBounds;
      if (self == null || (onlyDrawLeaves && !rendered.contains(node))) {
        ui.Rect? union;
        for (final child in data.childrenOf(node)) {
          final rect = bounds[child];
          if (rect != null) union = union?.expandToInclude(rect) ?? rect;
        }
        if (union != null) bounds[node] = union;
        return;
      }
      var left = self.left;
      var top = self.top;
      var right = self.right;
      var bottom = self.bottom;
      var expanded = false;
      final children = data.childrenOf(node);
      for (final child in children) {
        final cb = bounds[child];
        if (cb == null) continue;
        if (cb.left < left) {
          left = cb.left;
          expanded = true;
        }
        if (cb.top < top) {
          top = cb.top;
          expanded = true;
        }
        if (cb.right > right) {
          right = cb.right;
          expanded = true;
        }
        if (cb.bottom > bottom) {
          bottom = cb.bottom;
          expanded = true;
        }
      }
      final rect = expanded ? ui.Rect.fromLTRB(left, top, right, bottom) : self;
      bounds[node] = rect;
      if (children.isNotEmpty) {
        _minimumBranchExtent = math.min(_minimumBranchExtent, rect.longestSide);
      }
    });
    return bounds;
  }

  bool _sameNodeSet(Set<TreeNode<V>> a, Set<TreeNode<V>>? b) {
    if (b == null || a.length != b.length) return false;
    for (final node in a) {
      if (!b.contains(node)) return false;
    }
    return true;
  }

  ElementStore? _prepareLod() {
    if (mark.minSubtreeExtent <= 0 || !isKeyframeReady) return null;
    final scale = _scale;
    if (!scale.isFinite || scale <= 0) {
      _clearLod();
      return null;
    }
    final previous = _lodLevel;
    final zoom = math.log(scale) / math.ln2;
    final level =
        previous != null && zoom > previous - 1.06 && zoom <= previous + 0.06
        ? previous
        : zoom.ceil();
    if (_lodLevel == level && _subtreeBounds != null) return _lodStore;

    final data = renderData;
    if (data == null) return null;
    final root = effectiveStartRenderNode(data) ?? data.data.root;
    if (root == null) return null;
    final bounds = _subtreeBounds ??= _buildSubtreeBounds(data);

    final cached = _lodCache.remove(level);
    if (cached != null) {
      _lodCache[level] = cached;
      _lodLevel = level;
      if (!identical(cached.nodes, _lodNodes) &&
          !_sameNodeSet(cached.nodes, _lodNodes)) {
        _lodNodes = cached.nodes;
        _releasePicture();
      }
      return _lodStore = cached.store;
    }

    final extent = mark.minSubtreeExtent / math.pow(2, level);
    // No branch can be pruned. Share the committed topology and its index.
    if (extent < _minimumBranchExtent) {
      final nodes = data.topology;
      if (_lodStore != null) _releasePicture();
      _lodLevel = level;
      _lodNodes = nodes;
      _putLodCache(level, nodes, null);
      return _lodStore = null;
    }
    final rendered = data.renderNodes;
    final selected = LinkedHashSet<TreeNode<V>>.identity();
    final stack = <TreeNode<V>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final rect = bounds[node];
      if (rect == null) continue;
      selected.add(node);
      if (rect.longestSide > extent ||
          !rendered.contains(node) ||
          data.element(node) == null) {
        final children = data.childrenOf(node);
        if (children.isNotEmpty) {
          stack.addAll(children);
        }
      }
    }
    _lodLevel = level;
    if (_sameNodeSet(selected, _lodNodes)) {
      _putLodCache(level, _lodNodes!, _lodStore);
      return _lodStore;
    }

    // 全部可见节点均被选中时直接复用主 elementStore，避免重建完整 RTreeStore
    final ElementStore? store;
    if (selected.length == bounds.length) {
      store = null;
    } else if (!onlyDrawLeaves &&
        selected.length > 256 &&
        selected.length * 8 >= bounds.length) {
      // A dense level needs no second index. Filter the viewport's candidates
      // on demand. Sparse levels still benefit from their own small index.
      store = elementStore;
    } else {
      final elements = <Element>[];
      for (final node in selected) {
        final element = data.element(node);
        if (element != null && rendered.contains(node)) elements.add(element);
      }
      if (mark.drawEdge) elements.addAll(data.edgesWithin(selected));
      store = TreeElementStore()..addAll(elements);
    }
    _lodNodes = selected;
    _putLodCache(level, selected, store);
    _releasePicture();
    return _lodStore = store;
  }

  void _putLodCache(int level, Set<TreeNode<V>> nodes, ElementStore? store) {
    _lodCache.remove(level);
    if (_lodCache.length >= _maxLodCacheEntries) {
      _lodCache.remove(_lodCache.keys.first);
    }
    _lodCache[level] = (nodes: nodes, store: store);
  }

  @override
  List<Element> queryDrawElements(Boundary viewport) {
    final store = _prepareLod();
    if (store == null) return super.queryDrawElements(viewport);
    final candidates = store.searchSorted(viewport.asRect);
    if (!identical(store, elementStore)) return candidates;
    final active = _lodNodes!;
    return [
      for (final item in candidates)
        if (isRenderElement(item, activeNodes: active)) item,
    ];
  }

  @override
  Set<TreeNode<V>> activeRenderNodes(
    TreeLayoutRuntime<V, LayoutAttr, LayoutAttr> data,
  ) {
    if (mark.minSubtreeExtent <= 0) return super.activeRenderNodes(data);
    if (isDrawingTreeElements && isKeyframeReady && _lodNodes != null) {
      return _lodNodes!;
    }
    return _prepareLod() == null ? super.activeRenderNodes(data) : _lodNodes!;
  }

  @override
  bool isRenderNode(TreeNode<V> node) {
    if (mark.minSubtreeExtent <= 0) return super.isRenderNode(node);
    if (isDrawingTreeElements && isKeyframeReady && _lodNodes != null) {
      return _lodNodes!.contains(node);
    }
    return _prepareLod() == null
        ? super.isRenderNode(node)
        : _lodNodes!.contains(node);
  }

  ui.Picture? _picture;
  PaintResult _pictureResult = PaintResult.none;
  // 绘制变化可由父类合并的脏区处理，交互变化需要让全部瓦片失效
  _PictureChange _pictureChange = _PictureChange.none;

  @override
  PaintResult onDrawElements(Canvas2 canvas, Boundary viewport) {
    if (_pictureChange != _PictureChange.none) _releasePicture();
    _prepareLod();
    if (!mark.tileCache ||
        !context.option.advanceConfig.enableMarkTiling ||
        !coord.hasUnboundedContent ||
        !isKeyframeReady) {
      _releasePicture();
      return super.onDrawElements(canvas, viewport);
    }
    if ((_lodStore ?? elementStore).elementAllCount > 256) {
      final cache = _worldPictures ??= WorldPictureCache(
        capacity: math.max(1, context.option.advanceConfig.maxCacheMarkTiles),
      );
      return cache.paint(
        canvas,
        viewport.asRect,
        _scale,
        (recording, rect) =>
            super.onDrawElements(recording, RectBoundary.fromRect(rect)),
      );
    }
    if (_picture == null) {
      var left = double.infinity;
      var top = double.infinity;
      var right = double.negativeInfinity;
      var bottom = double.negativeInfinity;
      final store = _lodStore ?? elementStore;
      for (final element in store.values()) {
        final rect = store.boxFun(element);
        if (rect.left < left) left = rect.left;
        if (rect.top < top) top = rect.top;
        if (rect.right > right) right = rect.right;
        if (rect.bottom > bottom) bottom = rect.bottom;
      }
      if (!left.isFinite) return PaintResult.none;
      final recorder = ui.PictureRecorder();
      final recordingCanvas = Canvas2.from(
        canvas.repaintCall,
        ui.Canvas(recorder),
        counter: canvas.counter,
      );
      // 记录完整内容，平移与缩放由坐标系在回放时应用
      _pictureResult = super.onDrawElements(
        recordingCanvas,
        RectBoundary.fromRect(
          ui.Rect.fromLTRB(left - 1, top - 1, right + 1, bottom + 1),
        ),
      );
      _picture = recorder.endRecording();
    }
    canvas.drawPicture(_picture!);
    return _pictureResult;
  }

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) {
    if (dirtyArea.isFull || _pictureChange == _PictureChange.full) {
      _releasePicture();
    } else {
      _worldPictures?.invalidate(dirtyArea.dirtyList);
      _pictureChange = _PictureChange.none;
      _releaseWholePicture();
    }
    super.onConsumeDirtyArea(dirtyArea);
  }

  @override
  int incrementPaintVersion() {
    if (_pictureChange == _PictureChange.none) {
      _pictureChange = _PictureChange.paint;
    }
    return super.incrementPaintVersion();
  }

  @override
  void resetPaintVersion() {
    if (paintVersion != 0) _pictureChange = _PictureChange.full;
    super.resetPaintVersion();
  }

  @override
  int incrementInteractionVersion() {
    _invalidateInteraction();
    return super.incrementInteractionVersion();
  }

  @override
  void resetInteractionVersion() {
    if (interactionVersion != 0) _invalidateInteraction();
    super.resetInteractionVersion();
  }

  void _invalidateInteraction() {
    _clearLod();
    _pictureChange = _PictureChange.full;
  }

  @override
  void notifyKeyframeChanged() {
    _releasePicture();
    super.notifyKeyframeChanged();
  }

  @override
  ElementStore createElementStore() {
    final packed =
        !transformLayout.isDynamicLayout &&
        (renderData?.vertexNodeMap.length ?? 0) >= 512;
    if (mark.minSubtreeExtent <= 0) {
      return packed ? TreeElementStore() : super.createElementStore();
    }
    final _LodBoundsUpdates store = transformLayout.isDynamicLayout
        ? _TreeGridStore()
        : packed
        ? _PackedTreeStore()
        : _TreeRTreeStore();
    store.onBoundsChanged = (element) {
      if (element is LeafElement && _subtreeBounds != null) {
        _subtreeBounds = null;
        _lodCache.clear();
        super.releaseTileCache();
      } else if (_lodCache.isNotEmpty) {
        _lodCache.clear();
      }
      if (!identical(_lodStore, store) &&
          _lodStore?.getBounds(element) != null) {
        _lodStore!.update(element);
      }
    };
    return store;
  }

  @override
  void repaint({List<ui.Rect>? dirty}) {
    if (dirty == null || dirty.isEmpty) _clearLod();
    super.repaint(dirty: dirty);
  }

  @override
  void releaseTileCache() {
    _releasePicture();
    super.releaseTileCache();
  }

  void _releasePicture() {
    _pictureChange = _PictureChange.none;
    _worldPictures?.dispose();
    _worldPictures = null;
    _releaseWholePicture();
  }

  void _releaseWholePicture() {
    _picture?.dispose();
    _picture = null;
  }

  @override
  void dispose() {
    if (isDisposed) return;
    _clearTreeCache();
    super.dispose();
  }

  @override
  void clearNodeSet() {
    _clearTreeCache();
    super.clearNodeSet();
  }
}

enum _PictureChange { none, paint, full }

/// 在主索引写入前比较范围，节点移动和视口标签更新走同一条失效路径
mixin _LodBoundsUpdates on ElementStore {
  late final void Function(MarkElement) onBoundsChanged;

  @override
  void update(Element value) {
    if (value is MarkElement && getBounds(value) != value.paintBounds) {
      onBoundsChanged(value);
    }
    super.update(value);
  }
}

class _TreeGridStore = HashGridStore with _LodBoundsUpdates;
class _TreeRTreeStore = RTreeStore with _LodBoundsUpdates;
class _PackedTreeStore = TreeElementStore with _LodBoundsUpdates;
