import 'package:graviz/graviz.dart';

class DefaultScrollbarActionBuilder implements SliderActionBuilder {
  const DefaultScrollbarActionBuilder();

  @override
  ChartAction? build(SliderActionContext details) {
    if (details.phase == SliderActionPhase.end) {
      return null;
    }
    if (details.phase == SliderActionPhase.initial) {
      return CoordZoomToRangeAction(
        coord: details.coord,
        direction: details.visualDirection,
        range: details.targetRange,
        expandMaxZoom: true,
      );
    }
    final contentLength = details.state.contentLength;
    if (!contentLength.isFinite || contentLength < 0) {
      return null;
    }
    return CoordScrollAction(
      coord: details.coord,
      scrollX: details.visualDirection.isX
          ? details.targetRange.start.value * contentLength
          : null,
      scrollY: details.visualDirection.isX
          ? null
          : details.targetRange.start.value * contentLength,
      scrollTo: true,
    );
  }
}
