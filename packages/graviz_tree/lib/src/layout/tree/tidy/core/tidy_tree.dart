import 'inner_tidy_layout.dart';
import 'layout.dart';
import 'mode.dart';
import 'node.dart';

const int _nullId = -1;

final class TidyTree {
  TidyTree.withBasicLayout({required double parentChildMargin, required double peerMargin})
    : layoutType = TidyLayoutType.basic,
      _layout = BasicLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin);

  TidyTree.withTidyLayout({required double parentChildMargin, required double peerMargin})
    : layoutType = TidyLayoutType.tidy,
      _layout = InnerTidyLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin);

  TidyTree.withLayeredTidy({required double parentChildMargin, required double peerMargin})
    : layoutType = TidyLayoutType.layeredTidy,
      _layout = InnerTidyLayout.layered(parentChildMargin: parentChildMargin, peerMargin: peerMargin);

  TidyNode? root;
  TidyLayoutType layoutType;
  Layout _layout;
  final Map<int, TidyNode> _map = {};

  bool get isEmpty => root == null;

  Iterable<TidyNode> get nodes => _map.values;

  TidyNode? nodeById(int id) => _map[id];

  void changeLayout(TidyLayoutType type) {
    if (type == layoutType) {
      return;
    }

    final parentChildMargin = _layout.parentChildMargin;
    final peerMargin = _layout.peerMargin;
    _layout = switch (type) {
      TidyLayoutType.basic => BasicLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin),
      TidyLayoutType.tidy => InnerTidyLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin),
      TidyLayoutType.layeredTidy => InnerTidyLayout.layered(
        parentChildMargin: parentChildMargin,
        peerMargin: peerMargin,
      ),
    };
    layoutType = type;
  }

  TidyNode addNode(int id, double width, double height, [int parentId = _nullId]) {
    final node = TidyNode(id, width, height);
    if (isEmpty || parentId == _nullId) {
      root = node;
      _map
        ..clear()
        ..[id] = node;
      return node;
    }

    final parent = _map[parentId];
    if (parent == null) {
      throw ArgumentError.value(parentId, 'parentId', 'Parent node not found.');
    }

    final child = parent.appendChild(node);
    _map[id] = child;
    return child;
  }

  void removeNode(int id) {
    final node = _map[id];
    if (node == null) {
      return;
    }

    if (identical(node, root)) {
      root = null;
      _map.clear();
      return;
    }

    for (final descendant in node.iter()) {
      _map.remove(descendant.id);
    }
    node.parent?.removeChild(id);
    node.parent = null;
  }

  void data({
    required List<int> ids,
    required List<double> widths,
    required List<double> heights,
    required List<int> parentIds,
  }) {
    if (ids.length != widths.length || ids.length != heights.length || ids.length != parentIds.length) {
      throw ArgumentError('ids, widths, heights, and parentIds must match.');
    }

    for (var i = 0; i < ids.length; i += 1) {
      addNode(ids[i], widths[i], heights[i], parentIds[i]);
    }
  }

  void layout() {
    final root = this.root;
    if (root == null) {
      return;
    }
    _layout.layout(root);
  }

  List<double> getPos() {
    final positions = <double>[];
    for (final entry in _map.entries) {
      final node = entry.value;
      positions
        ..add(entry.key.toDouble())
        ..add(node.x)
        ..add(node.y);
    }
    return positions;
  }
}
