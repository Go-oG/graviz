import 'package:graviz/graviz.dart';

class PolygonLayout extends StaticMarkLayout {
  const PolygonLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    for (final node in elementList) {
      if (node is! LeafElement) {
        continue;
      }
      final xPos = _computePosition(node, Dim.x);
      final yPos = _computePosition(node, Dim.y);
      if (xPos == null || yPos == null) {
        node.clearAttr();
        continue;
      }
      var region = node.attr;
      if (region is! PolyLayoutAttr) {
        region = PolyLayoutAttr();
      }
      region.xList = xPos.toList();
      region.yList = yPos.toList();
      node.attr = region;
    }
  }

  Iterable<Normalized>? _computePosition(LeafElement node, Dim dim) {
    final pos = dim.isX ? node.datum.xList : node.datum.yList;
    if (pos.isEmpty) {
      return null;
    }
    return pos.map((e) => e.pos);
  }
}
