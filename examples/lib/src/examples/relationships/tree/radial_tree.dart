import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final radialTreeExample = ExampleItem(
  "径向树",
  'assets/previews/relationships/tree/radial_tree.png',
  sourceCode: exampleSources['relationships/tree/radial_tree.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeRadialLayout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
