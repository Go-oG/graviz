import 'dart:ui';

import '../../../data/model.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../../data/flare2.dart';


const _depthStyles = [
  PaintStyle(fillColor: Color(0xFFEAF1FF), strokeColor: Color(0xFF45699B), strokeWidth: 1.8),
  PaintStyle(fillColor: Color(0xFFE8F7F1), strokeColor: Color(0xFF3E8B6D), strokeWidth: 1.4),
  PaintStyle(fillColor: Color(0xFFFFF4D7), strokeColor: Color(0xFFB98218), strokeWidth: 1.2),
  PaintStyle(fillColor: Color(0xFFFFE8E2), strokeColor: Color(0xFFC45F43), strokeWidth: 1),
  PaintStyle(fillColor: Color(0xFFF0E9FF), strokeColor: Color(0xFF7752B8), strokeWidth: 0.8),
];

ChartOption buildTreeMap() => ChartOption(marks: [buildTreeMapMark()], coord: [CustomCoord()]);

ChartOption buildTreeMapWithLayout(TreeMapLayout<TreeItem, LayoutAttr> layout) {
  return ChartOption(marks: [buildTreeMapMark(layout)], coord: [CustomCoord()]);
}

TreeMapMark<TreeItem> buildTreeMapMark([TreeMapLayout<TreeItem, LayoutAttr>? layout]) {
  return TreeMapMark(
    transformLayout: layout ?? SunburstTransform(valueFun: (node) => node.data.value ?? 0),
    encoders: [
      TreeMapMark.depthStyleEncoder<TreeItem>(
        (_, depth) => _depthStyles[depth % _depthStyles.length],
      ),
    ],
    onlyDrawLeaf: false,
    dataProvider: ConstTreeDataProvider(
      treeFromMap<TreeItem>(
        flare2Data,
        builder: (String a, double? b, TreeItem? c) {
          return TreeItem("${c?.id}_$a", a, value: b);
        },
      ),
      idGetter: (node) => node.data.id,
    ),
  );
}
