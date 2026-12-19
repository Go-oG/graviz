import '../../../model/base.dart';
import 'axis.dart' as e4;
import 'axis_multi.dart' as e3;
import 'axis_polar.dart' as e2;
import 'axis_zoom.dart' as zoom;
import 'render.dart' as e5;

final axisGroup = ExampleGroup("坐标轴", [
  e2.axisPolarExample,
  e3.axisMultiExample,
  zoom.axisZoomExample,
  e4.axisExample,
  e5.renderExample,
]);
