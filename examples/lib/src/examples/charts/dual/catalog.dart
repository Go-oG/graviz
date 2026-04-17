import '../../../model/base.dart';
import 'dual_aggregated_line_area.dart' as e2;
import 'dual_axis_bar.dart' as e4;
import 'dual_axis_line_bar.dart' as e5;
import 'dual_axis_multi_line_bar.dart' as e6;
import 'dual_axis_stacked_group_bar.dart' as e7;
import 'line_bar.dart' as e0;
import 'multi_line.dart' as e1;
import 'multi_line_sync.dart' as e8;
import 'pareto.dart' as e3;

final dualGroup = ExampleGroup("多轴图", [
  e0.lineBarExample,
  e1.multiLineExample,
  e2.dualAggregatedLineAreaExample,
  e3.paretoExample,
  e4.dualAxisBarExample,
  e5.dualAxisLineBarExample,
  e6.dualAxisMultiLineBarExample,
  e7.dualAxisStackedGroupBarExample,
  e8.multiLineSyncExample,
]);
