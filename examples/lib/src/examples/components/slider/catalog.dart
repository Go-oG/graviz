import '../../../model/base.dart';
import 'focus_context.dart';
import 'slider.dart';
import 'slider_adapter.dart' as e1;
import 'slider_custom.dart' as e2;
import 'slider_handle_icon.dart' as e3;
import 'slider_multi_axis_mark.dart' as e5;
import 'slider_multi_axis_view.dart' as e4;
import 'slider_wheel.dart' as e0;

final sliderGroup = ExampleGroup("缩略轴", [
  e0.sliderWheelExample,
  e1.sliderAdapterExample,
  e2.sliderCustomExample,
  sliderExample,
  focusContextExample,
  e3.sliderHandleIconExample,
  e4.sliderMultiAxisViewExample,
  e5.sliderMultiAxisMarkExample,
]);
