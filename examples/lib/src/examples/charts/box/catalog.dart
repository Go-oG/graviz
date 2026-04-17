import '../../../model/base.dart';
import 'box.dart' as e0;
import 'box_plot.dart';
import 'boxplot.dart' as e2;
import 'boxplot_1d.dart' as e5;
import 'boxplot_outlier.dart' as e3;
import 'group_box.dart' as e1;
import 'group_boxplot_outlier.dart' as e4;
import 'polar_boxplot.dart' as e6;

final boxGroup = ExampleGroup('箱线图', [
  boxPlotExample,
  e0.boxExample,
  e1.groupBoxExample,
  e2.boxplotExample,
  e3.boxplotOutlierExample,
  e4.groupBoxplotOutlierExample,
  e5.boxplot1dExample,
  e6.polarBoxplotExample,
]);
