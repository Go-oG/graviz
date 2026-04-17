import 'layout.dart';

final class TidyData {
  TidyNode? threadLeft;
  TidyNode? threadRight;
  TidyNode? extremeLeft;
  TidyNode? extremeRight;

  double shiftAcceleration = 0;
  double shiftChange = 0;

  double modifierToSubtree = 0;
  double modifierThreadLeft = 0;
  double modifierThreadRight = 0;
  double modifierExtremeLeft = 0;
  double modifierExtremeRight = 0;
}

final class TidyNode {
  TidyNode(this.id, this.width, this.height);

  factory TidyNode.withChild(int id, double width, double height, TidyNode child) {
    return TidyNode(id, width, height)..appendChild(child);
  }

  factory TidyNode.withChildren(int id, double width, double height, Iterable<TidyNode> children) {
    final node = TidyNode(id, width, height);
    for (final child in children) {
      node.appendChild(child);
    }
    return node;
  }

  int id;
  double width;
  double height;
  double x = 0;
  double y = 0;
  double relativeX = 0;
  double relativeY = 0;
  BoundingBox? _bbox;
  TidyNode? parent;
  final List<TidyNode> children = [];
  TidyData? tidy;

  BoundingBox get bbox => _bbox ??= BoundingBox();

  set bbox(BoundingBox value) => _bbox = value;

  int get depth {
    var depth = 0;
    var node = this;
    while (node.parent != null) {
      node = node.parent!;
      depth += 1;
    }
    return depth;
  }

  double get bottom => height + y;

  TidyData get tidyData => tidy!;

  TidyNode appendChild(TidyNode child) {
    child.parent = this;
    if (child.children.isNotEmpty) {
      child._resetParentLinksOfChildren();
    }
    children.add(child);
    return child;
  }

  void _resetParentLinksOfChildren() {
    for (final child in children) {
      child.parent = this;
      if (child.children.isNotEmpty) {
        child._resetParentLinksOfChildren();
      }
    }
  }

  void removeChild(int id) {
    children.removeWhere((node) => node.id == id);
  }

  bool intersects(TidyNode other) {
    return x - width / 2 < other.x + other.width / 2 &&
        x + width / 2 > other.x - other.width / 2 &&
        y < other.y + other.height &&
        y + height > other.y;
  }

  Iterable<TidyNode> iter() sync* {
    final stack = <TidyNode>[this];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      yield node;
      final kids = node.children;
      for (var i = kids.length - 1; i >= 0; i -= 1) {
        stack.add(kids[i]);
      }
    }
  }

  void preOrderTraversal(void Function(TidyNode node) visit) {
    final stack = <TidyNode>[this];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      visit(node);
      final kids = node.children;
      for (var i = kids.length - 1; i >= 0; i -= 1) {
        stack.add(kids[i]);
      }
    }
  }

  void preOrderTraversalWithDepth(void Function(TidyNode node, int depth) visit) {
    final nodeStack = <TidyNode>[this];
    final depthStack = <int>[0];
    while (nodeStack.isNotEmpty) {
      final node = nodeStack.removeLast();
      final depth = depthStack.removeLast();
      visit(node, depth);
      final kids = node.children;
      final nextDepth = depth + 1;
      for (var i = kids.length - 1; i >= 0; i -= 1) {
        nodeStack.add(kids[i]);
        depthStack.add(nextDepth);
      }
    }
  }

  void postOrderTraversal(void Function(TidyNode node) visit) {
    final nodeStack = <TidyNode>[this];
    final stateStack = <int>[0];
    while (nodeStack.isNotEmpty) {
      final node = nodeStack.removeLast();
      final state = stateStack.removeLast();
      if (state != 0) {
        visit(node);
        continue;
      }

      final kids = node.children;
      if (kids.isEmpty) {
        visit(node);
        continue;
      }

      nodeStack.add(node);
      stateStack.add(1);
      for (var i = kids.length - 1; i >= 0; i -= 1) {
        nodeStack.add(kids[i]);
        stateStack.add(0);
      }
    }
  }

  void bfsTraversalWithDepth(void Function(TidyNode node, int depth) visit) {
    final nodeQueue = <TidyNode>[this];
    final depthQueue = <int>[0];
    var cursor = 0;
    while (cursor < nodeQueue.length) {
      final node = nodeQueue[cursor];
      final depth = depthQueue[cursor];
      cursor++;
      visit(node, depth);
      final kids = node.children;
      final nextDepth = depth + 1;
      for (var i = 0; i < kids.length; i++) {
        nodeQueue.add(kids[i]);
        depthQueue.add(nextDepth);
      }
    }
  }

  String describe() {
    final buffer = StringBuffer();
    _describeInto(buffer, 0);
    return buffer.toString();
  }

  void _describeInto(StringBuffer buffer, int indent) {
    final prefix = ' ' * indent;
    final tidyData = tidy;
    if (tidyData == null) {
      buffer.writeln(
        '${prefix}x: $x, y: $y, width: $width, height: $height, '
        'rx: $relativeX, id: $id',
      );
    } else {
      buffer.writeln(
        '${prefix}x: $x, y: $y, width: $width, height: $height, '
        'rx: $relativeX, mod: ${tidyData.modifierToSubtree}, id: $id',
      );
    }
    for (final child in children) {
      child._describeInto(buffer, indent + 4);
    }
  }
}
