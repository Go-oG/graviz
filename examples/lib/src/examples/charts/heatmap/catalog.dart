import '../../../model/base.dart';
import 'cell_aggregated.dart';
import 'cell_basic.dart';
import 'cell_heatmap.dart';
import 'cell_quantile.dart';
import 'cell_quantize.dart';
import 'cell_threshold.dart';
import 'heatmap.dart';
import 'heatmap_density.dart';
import 'mouse_heatmap.dart';

final heatmapGroup = ExampleGroup('色块与热力图', [
  cellHeatmapExample,
  cellThresholdExample,
  cellQuantileExample,
  cellQuantizeExample,
  cellAggregatedExample,
  heatmapExample,
  heatmapDensityExample,
  mouseHeatmapExample,
  cellBasicExample,
]);
