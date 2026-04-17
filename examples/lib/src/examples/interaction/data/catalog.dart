import '../../../model/base.dart';
import 'area_element_point_move.dart' as e1;
import 'area_normalize_y_element_point_move.dart' as e2;
import 'bar_element_point_move.dart' as e5;
import 'bar_normalize_y_element_point_move.dart' as e6;
import 'column_element_point_move.dart' as e3;
import 'column_normalize_y_element_point_move.dart' as e4;
import 'line_element_point_move.dart' as e0;
import 'line_element_point_move_polar.dart' as e7;
import 'pie_element_point_move.dart' as e8;

final dataGroup = ExampleGroup("数形交互", [
  e0.lineElementPointMoveExample,
  e1.areaElementPointMoveExample,
  e2.areaNormalizeYElementPointMoveExample,
  e3.columnElementPointMoveExample,
  e4.columnNormalizeYElementPointMoveExample,
  e5.barElementPointMoveExample,
  e6.barNormalizeYElementPointMoveExample,
  e7.lineElementPointMovePolarExample,
  e8.pieElementPointMoveExample,
]);
