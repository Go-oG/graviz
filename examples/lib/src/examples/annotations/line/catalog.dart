import '../../../model/base.dart';
import 'anomaly_area_line.dart' as e6;
import 'histogram_mean_line.dart' as e0;
import 'interval_mean_line.dart' as e1;
import 'interval_threshold.dart' as e2;
import 'point_line.dart' as e3;
import 'quadrant_scatter.dart' as e5;

final lineAnnotationGroup = ExampleGroup("线标注", [
  e0.histogramMeanLineExample,
  e1.intervalMeanLineExample,
  e2.intervalThresholdExample,
  e3.pointLineExample,
  e5.quadrantScatterExample,
  e6.anomalyAreaLineExample,
]);
