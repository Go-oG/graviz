import '../../../model/base.dart';
import 'partition_chart.dart';
import 'partition_sorted.dart';
import 'philosophy_treemap.dart' as philosophy;
import 'rect.dart';
import 'treemap_chart.dart';
import 'treemap_drill_down.dart';

final treemapLayoutGroup = ExampleGroup('矩形树图与火焰图', [
  treemapExample,
  philosophy.treemapExample,
  treemapDrillDownExample,
  rectTreeMapExample,
  partitionExample,
  partitionSortedExample,
]);
