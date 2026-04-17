import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

abstract class SankeyAlign {
  const SankeyAlign();

  num align(SankeyRuntime dr, Vertex node, int x, SankeyVAttr attr);
}

class SankeyLeftAlign extends SankeyAlign {
  const SankeyLeftAlign();

  @override
  num align(SankeyRuntime dr, Vertex node, int n, SankeyVAttr attr) {
    return attr.depth;
  }
}

class SankeyRightAlign extends SankeyAlign {
  const SankeyRightAlign();

  @override
  num align(SankeyRuntime dr, Vertex node, int n, SankeyVAttr attr) {
    return (n - 1 - attr.treeHeight);
  }
}

class SankeyJustifyAlign extends SankeyAlign {
  const SankeyJustifyAlign();

  @override
  num align(SankeyRuntime dr, Vertex node, int n, SankeyVAttr attr) {
    if (attr.sourceLinks.isEmpty) {
      return n - 1;
    }
    return attr.depth;
  }
}

class SankeyCenterAlign extends SankeyAlign {
  const SankeyCenterAlign();

  @override
  num align(SankeyRuntime dr, Vertex node, int n, SankeyVAttr attr) {
    if (attr.targetLinks.isNotEmpty) {
      return attr.depth;
    }
    if (attr.sourceLinks.isNotEmpty) {
      int deep = dr.edgeAttr(attr.sourceLinks[0]).target.depth;
      for (var link in attr.sourceLinks) {
        final element = dr.edgeAttr(link).target;
        if (element.depth < deep) {
          deep = element.depth;
        }
      }
      return deep - 1;
    }
    return 0;
  }
}
