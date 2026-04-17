import 'package:graviz/graviz.dart';

abstract interface class SliderBuilder {
  const SliderBuilder();

  void draw(Canvas2 canvas, SliderBuildContext details);
}

class DefaultSliderBuilder implements SliderBuilder {
  const DefaultSliderBuilder();

  @override
  void draw(Canvas2 canvas, SliderBuildContext details) {
    details.spec.track.draw(canvas, details);
    details.spec.selection.draw(canvas, details);
    final handle = details.spec.handle;
    if (handle == null) {
      return;
    }
    handle.draw(canvas, details, SliderPart.startHandle);
    handle.draw(canvas, details, SliderPart.endHandle);
  }
}
