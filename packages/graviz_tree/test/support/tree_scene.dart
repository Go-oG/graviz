import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

Tree<String> sampleTree() => Tree<String>()
  ..add(null, 'root')
  ..add('root', 'branch')
  ..add('branch', 'a')
  ..add('branch', 'b')
  ..add('root', 'other');

String nodeId(TreeNode<String> node) => node.data;

Future<TreeScene> showTree(
  WidgetTester tester, {
  Tree<String>? tree,
  HierarchicalLayout<String, LayoutAttr, LayoutAttr>? layout,
  List<Interaction> interactions = const [],
  bool onlyDrawLeaf = false,
  int? maxVisibleDepth,
  bool overlay = false,
  double minSubtreeExtent = 0,
  DataLabel? label,
  LineStyle? lineStyle,
  List<double> dash = const [],
  TreeDrillController<String>? drill,
  ShapeSpec? shape,
  TreeDataProvider<String>? source,
  TreeExpansionController<String>? expansion,
}) async {
  tree ??= sampleTree();
  final marks = <BaseTreeMark<String>>[];
  for (final id in ['tree', if (overlay) 'overlay']) {
    final provider = source ?? ConstTreeDataProvider(tree, idGetter: nodeId);
    final effectiveLayout =
        layout ??
        RectTreeMapLayout<String>(layout: const SquareLayout(), valueFun: (node) => node.isLeaf ? 1 : 0, round: false);
    marks.add(
      effectiveLayout is TreeMapLayout<String, LayoutAttr>
          ? TreeMapMark<String>(
              id: id,
              dataProvider: provider,
              transformLayout: effectiveLayout,
              onlyDrawLeaf: onlyDrawLeaf,
              label: label,
              maxVisibleDepth: maxVisibleDepth,
              expansionController: expansion,
            )
          : TreeMark<String>(
              id: id,
              dataProvider: provider,
              layout: effectiveLayout,
              onlyDrawLeaf: onlyDrawLeaf,
              lineStyle: lineStyle,
              dash: dash,
              drillController: drill,
              defaultShape: shape ?? ShapeSpec.circle,
              maxVisibleDepth: maxVisibleDepth,
              minSubtreeExtent: minSubtreeExtent,
              label: label,
              expansionController: expansion,
            ),
    );
  }
  final option = ChartOption(
    marks: marks,
    coord: [CustomCoord()],
    interactions: interactions,
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    toolTip: null,
  );
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  return TreeScene(option, [
    for (final mark in option.marks)
      option.context!.viewManager.markViewMap[mark]! as BaseTreeView<String, BaseTreeMark<String>>,
  ]);
}

class TreeScene {
  final ChartOption option;
  final List<BaseTreeView<String, BaseTreeMark<String>>> views;
  TreeScene(this.option, this.views);

  BaseTreeView<String, BaseTreeMark<String>> get view => views.first;
  Context get context => option.context!;
  Tree<String> get tree => view.renderData!.data;
  TreeNode<String> node(String id) => tree.getNode(id)!;
  LeafElement element(String id) => view.renderData!.element(node(id))!;
  fw.Offset position(String id) => view.localToGlobal(element(id).boundary.boxCenter, includeScroll: true);
  GestureEvent event(String id, {GestureType type = GestureType.tap}) => GestureEvent(
    type: type,
    rawEvent: PointerDownEvent(position: position(id)),
  );

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    for (final interaction in option.interactions) {
      interaction.dispose();
    }
    for (final mark in option.marks.cast<BaseTreeMark<String>>()) {
      mark.dataProvider.dispose();
      mark.transformLayout.dispose();
    }
    expect(tester.takeException(), isNull);
  }
}
