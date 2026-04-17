import '../../../model/base.dart';
import 'compact_tree.dart' as t1;
import 'd3_dendrogram.dart' as t2;
import 'd3_tree.dart' as t3;
import 'dendrogram.dart' as t4;
import 'edge_bundling.dart' as t20;
import 'fishbone.dart' as t5;
import 'indented.dart' as t7;
import 'mind_map.dart' as t8;
import 'radial_tree.dart' as t10;
import 'tidy_tree.dart' as t18;
import 'tree.dart' as t21;
import 'tree_layouts.dart' as t19;

final treeLayoutGroup = ExampleGroup("树布局", [
  t21.treeExample,
  t19.treeLayoutsExample,
  t20.edgeBundlingExample,
  t1.compactTreeExample,
  t3.d3TreeExample,
  t2.d3DendrogramExample,
  t4.dendrogramExample,
  t5.fishboneExample,
  t7.indentedTreeExample,
  t8.mindMapExample,
  t10.radialTreeExample,
  t18.tidyTreeExample,
]);
