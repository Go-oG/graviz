import '../../../model/base.dart';
import 'circular.dart';
import 'collision_detection.dart';
import 'concentric.dart';
import 'dagre.dart';
import 'force/disjoint_force_directed_graph.dart';
import 'force/force_atlas2.dart';
import 'force/force_directed.dart';
import 'force/force_directed_graph.dart';
import 'force/force_graph.dart';
import 'force/force_graph_disjoint.dart';
import 'force/mobile_patent_suits.dart';
import 'grid.dart';
import 'hexagon.dart';
import 'mds.dart';
import 'radial.dart';
import 'random.dart';

final networkGroup = ExampleGroup('网络布局', [
  forceGraphExample,
  forceGraphDisjointExample,
  forceDirectedGraphExample,
  disjointForceDirectedGraphExample,
  mobilePatentSuitsExample,
  collisionDetectionExample,
  circularLayoutExample,
  concentricLayoutExample,
  radialLayoutExample,
  gridLayoutExample,
  randomLayoutExample,
  dagreLayoutExample,
  mdsLayoutExample,
  forceAtlas2Example,
  forceDirectedExample,
  hexagonExample,
]);
