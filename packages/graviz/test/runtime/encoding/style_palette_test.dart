import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  testWidgets('分类颜色按 domain 数量采样调色板并应用偏移', (tester) async {
    final styleEncoder = Encoder<Map<String, Object>>.of(
      dim: Dim.style,
      accessor: (row, _) => row['name'],
      scale: ScaleSpec(
        colorInterpolator: Palette.spectral(),
        paletteOffset: (t) => t * 0.8 + 0.1,
      ),
    );
    final mark = PointMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['value']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['value']),
        styleEncoder,
      ],
      dataProvider: ConstDataProvider([
        {'name': 'A', 'value': 1},
        {'name': 'B', 'value': 2},
        {'name': 'C', 'value': 3},
      ]),
      animation: null,
    );
    final controller = ChartController();

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(
          width: 400,
          height: 300,
          child: Chart(
            ChartOption(marks: [mark], interactions: const []),
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scale = controller.context!.scaleManager.get(mark, styleEncoder)!;
    expect(scale, isA<OrdinalScale<Object, fw.Color>>());
    expect(scale.map('A'), Palette.interpolateSpectral(0.1));
    expect(scale.map('B'), Palette.interpolateSpectral((1 / 3) * 0.8 + 0.1));
    expect(scale.map('C'), Palette.interpolateSpectral((2 / 3) * 0.8 + 0.1));

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}
