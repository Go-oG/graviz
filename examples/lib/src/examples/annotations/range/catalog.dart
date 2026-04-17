import '../../../model/base.dart';
import 'bar_range.dart' as e2;
import 'line_range.dart' as e1;
import 'point_range.dart' as e0;

final rangeAnnotationGroup = ExampleGroup("区间标注", [
  e0.pointRangeExample,
  e1.lineRangeExample,
  e2.barRangeExample,
]);
