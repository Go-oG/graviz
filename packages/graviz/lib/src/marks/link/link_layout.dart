import 'package:graviz/graviz.dart';

final class LinkLayout extends StaticMarkLayout {
  const LinkLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as LinkMark;
    final xScale = view.scaleOf(mark, Dim.x);
    final yScale = view.scaleOf(mark, Dim.y);
    if (xScale == null || yScale == null) {
      return;
    }

    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }
      final xRange = _pickRange(element.datum, xScale, isX: true);
      final yRange = _pickRange(element.datum, yScale, isX: false);
      if (xRange == null || yRange == null) {
        element.clearAttr();
        continue;
      }

      var region = element.attr;
      if (region is! LinkLayoutAttr) {
        region = LinkLayoutAttr();
      }
      region.startX = xRange.first;
      region.endX = xRange.second;
      region.startY = yRange.first;
      region.endY = yRange.second;
      region.arrow = mark.arrow;
      region.arrowSize = mark.arrowSize;
      region.cornerRatio = mark.cornerRatio;
      element.attr = region;
    }
  }

  Pair<Normalized, Normalized>? _pickRange(Datum datum, Scale scale, {required bool isX}) {
    final positions = isX ? datum.xList : datum.yList;
    final startPosition = positions.firstOrNull;
    final endPosition = positions.lastOrNull ?? startPosition;
    final start = PositionPicker.pickPosition(startPosition, scale);
    final end = PositionPicker.pickPosition(endPosition, scale);
    if (start == null || end == null) {
      return null;
    }
    return Pair(start, end);
  }
}
