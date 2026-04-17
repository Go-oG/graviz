import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  test('JsonGraphDataProvider builds graph from nodes and links', () async {
    const json = '''
{
  "nodes": [
    {"id": "a", "group": 1},
    {"id": "b", "group": 2}
  ],
  "links": [
    {"source": "a", "target": "b", "value": 3}
  ]
}
''';

    final provider = jsonGraphData(json);

    await provider.init();

    expect(provider.graph.vertexCount, 2);
    expect(provider.graph.edgeCount, 1);
    expect(provider.graph.vertexOf('a').data?['group'], 1);
    expect(provider.graph.edgeIterator.single.weight, 3);
  });

  test('CSVGraphDataProvider builds graph from edge list rows', () async {
    const csv = '''
source,target,value
a,b,2.5
b,c,1
''';

    final provider = csvGraphData(csv);

    await provider.init();

    expect(provider.graph.vertexCount, 3);
    expect(provider.graph.edgeCount, 2);
    expect(provider.graph.edgeFrom('a', 'b')?.weight, 2.5);
  });

  test('HexParallelLayout.computeRow guards empty input', () {
    final layout = HexParallelLayout<Object>();

    expect(layout.computeRow(0), 1);
    expect(layout.computeRow(1), 1);
    expect(layout.computeRow(4), 2);
  });

  test('HexRectLayout.computeRowAndCol never returns zero rows or cols', () {
    final layout = HexRectLayout<Object>();

    final result = layout.computeRowAndCol(10, 0, 0, 0, false);

    expect(result[0], greaterThanOrEqualTo(1));
    expect(result[1], greaterThanOrEqualTo(1));
  });

  test('HexRectLayout row priority also guards zero-sized view', () {
    final layout = HexRectLayout<Object>(rowFirst: true);

    final result = layout.computeRowAndCol(3, 0, 0, 0, true);

    expect(result[0], greaterThanOrEqualTo(1));
    expect(result[1], greaterThanOrEqualTo(1));
  });

  testWidgets(
    'ForceCollideMarkTransform separates overlapping points before shape creation',
    (tester) async {
      final controller = ChartController();
      final mark = PointMark<Map<String, num>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
          Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
        ],
        dataProvider: ConstDataProvider([
          {'id': 1, 'x': 1, 'y': 1},
          {'id': 2, 'x': 1, 'y': 1},
          {'id': 3, 'x': 1, 'y': 1},
        ], idGetter: (row) => row['id'].toString()),
        transforms: const [ForceCollideMarkTransform()],
      );
      final option = ChartOption(marks: [mark], interactions: const []);

      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(
            width: 400,
            height: 300,
            child: Chart(option, controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final view = controller.context!.viewManager.markViewMap[mark]!;
      final elements = view.getAllElements().whereType<LeafElement>().toList();
      expect(elements, hasLength(3));
      for (var i = 0; i < elements.length; i++) {
        final attr = elements[i].attr!;
        expect(attr.layoutOffset, isNotNull);
        expect(elements[i].boundary.asRect, attr.createBoundary(view)!.asRect);
        for (var j = i + 1; j < elements.length; j++) {
          final minDistance =
              (elements[i].boundary.size.longestSide +
                  elements[j].boundary.size.longestSide) /
              2;
          expect(
            (elements[i].boundary.boxCenter - elements[j].boundary.boxCenter)
                .distance,
            greaterThanOrEqualTo(minDistance),
          );
        }
      }

      await tester.pumpWidget(const fw.SizedBox.shrink());
      controller.dispose();
    },
  );
}
