import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('Cartesian 默认保持坐标轴方向', () {
    final view = GridCoordView(_FakeContext(), Cartesian());

    expect(view.visualAxisOf(AxisDim.x), AxisDim.x);
    expect(view.visualAxisOf(AxisDim.y), AxisDim.y);
  });

  test('Cartesian transposed 交换逻辑轴和视觉轴', () {
    final view = GridCoordView(_FakeContext(), Cartesian(transposed: true));
    final data = NormalizedOffset.of(0.2, 0.8);

    expect(view.visualAxisOf(AxisDim.x), AxisDim.y);
    expect(view.visualAxisOf(AxisDim.y), AxisDim.x);
    expect(view.dataAxisOf(AxisDim.x), AxisDim.y);
    expect(view.dataAxisOf(AxisDim.y), AxisDim.x);
    expect(view.visualPositionOfData(data), NormalizedOffset.of(0.8, 0.2));
    expect(view.dataPositionOfVisual(view.visualPositionOfData(data)), data);
  });

  test('Cartesian copyWith 保留 transposed', () {
    final copied = Cartesian(transposed: true).copyWith(id: 'copied');

    expect(copied, isA<Cartesian>());
    expect((copied as Cartesian).transposed, true);
  });

  testWidgets('Cartesian transposed 按视觉方向构建坐标轴', (tester) async {
    final controller = ChartController();
    final option = ChartOption(
      coord: [Cartesian(transposed: true)],
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [
            Encoder.of(dim: Dim.x, fieldName: 'category', accessor: (row, _) => row['category']),
            Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (row, _) => row['value']),
          ],
          dataProvider: ConstDataProvider([
            {'category': 'A', 'value': 10},
            {'category': 'B', 'value': 20},
          ]),
        ),
      ],
      interactions: const [],
    );

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pump();

    final coord = controller.context!.viewManager.coordView!;
    final logicalX = coord.axisViewList.singleWhere((axis) => axis.encoder.dim.isX);
    final logicalY = coord.axisViewList.singleWhere((axis) => axis.encoder.dim.isY);
    expect(logicalX, isA<YAxisView>());
    expect(logicalY, isA<XAxisView>());
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

final class _FakeContext extends Fake implements Context {}
