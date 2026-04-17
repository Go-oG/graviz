import '../../../model/base.dart';
import 'circle.dart';
import 'rect.dart';
import 'rect_bar.dart';
import 'rect_col.dart';
import 'rect_frame.dart';
import 'rect_pie.dart';
import 'rect_ring.dart';
import 'rect_row.dart';

final facetGroup = ExampleGroup('分面', [
  rectRowExample,
  rectColExample,
  rectExample,
  rectBarExample,
  rectPieExample,
  circleExample,
  rectFrameExample,
  rectRingExample,
]);
