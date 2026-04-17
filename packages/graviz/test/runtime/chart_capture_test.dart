import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

const _barColor = Color(0xFF174AC7);
const _lineColor = Color(0xFFE11A39);
const _titleColor = Color(0xFF23B67F);
const _markBackground = Color(0xFFF6E525);
const _transparent = Color(0x00000000);

void main() {
  testWidgets('整图、矩形和 Coord 截图使用 Chart 的逻辑坐标', (tester) async {
    final chart = await _mountChart(tester);
    final whole = await _capture(tester, chart.capturePng);
    final region = await _capture(
      tester,
      () => chart.capturePng(region: const Rect.fromLTWH(110, 0, 100, 35), pixelRatio: 2),
    );
    final edge = await _capture(tester, () => chart.capturePng(region: const Rect.fromLTWH(310, 230, 30, 30)));
    final coord = await _capture(tester, () => chart.captureCoordPng('sales'));
    final plot = await _capture(tester, () => chart.captureCoordPng('sales', plotOnly: true));

    expect(whole.size, const Size(320, 240));
    expect(region.size, const Size(200, 70));
    expect(edge.size, const Size(10, 10));
    expect(whole.pixelsOf(_titleColor), isNotEmpty);
    expect(region.pixelsOf(_titleColor), isNotEmpty);
    expect(coord.pixelsOf(_titleColor), isEmpty);
    expect(coord.size.width, greaterThan(plot.size.width));
    expect(coord.size.height, greaterThan(plot.size.height));
    expect(plot.pixelsOf(_barColor), isNotEmpty);
    expect(plot.pixelsOf(_lineColor), isNotEmpty);

    await tester.pumpWidget(const fw.SizedBox());
    chart.dispose();
  });

  testWidgets('单独导出的 Mark 背景透明且在缩放平移后与绘图区像素对齐', (tester) async {
    final chart = await _mountChart(tester);
    final before = await _capture(tester, () => chart.captureMarkPng('line', pixelRatio: 2));
    final viewport = chart.context!.viewManager.coordViewById('sales')!.xViewPort;
    viewport.setMaxZoom(4);
    expect(viewport.zoomAtView(2), true);
    expect(viewport.scrollBy(20), true);
    await tester.pumpAndSettle();

    final plot = await _capture(tester, () => chart.captureCoordPng('sales', plotOnly: true, pixelRatio: 2));
    final mark = await _capture(tester, () => chart.captureMarkPng('line', pixelRatio: 2));
    final filled = await _capture(tester, () => chart.captureMarkPng('line', backgroundColor: _titleColor));
    final bars = await _capture(tester, () => chart.captureMarkPng('bars'));

    expect(mark.size, plot.size);
    expect(mark.size, before.size);
    expect(mark.pixelsOf(_lineColor), isNotEmpty);
    expect(mark.pixelsOf(_lineColor), isNot(equals(before.pixelsOf(_lineColor))));
    expect(mark.pixelsOf(_lineColor), plot.pixelsOf(_lineColor));
    expect(mark.pixelsOf(_barColor), isEmpty);
    expect(mark.pixelsOf(_transparent), isNotEmpty);
    expect(bars.pixelsOf(_barColor), isNotEmpty);
    expect(bars.pixelsOf(_markBackground), isEmpty);
    expect(filled.pixelsOf(_titleColor), isNotEmpty);
    expect(filled.pixelsOf(_transparent), isEmpty);

    await tester.pumpWidget(const fw.SizedBox());
    chart.dispose();
  });

  testWidgets('并排的 Coord 各自从正确的画布位置裁剪', (tester) async {
    final chart = ChartController();
    final option = ChartOption(
      marks: const [],
      padding: const fw.EdgeInsets.symmetric(horizontal: 20),
      coord: [
        Cartesian(id: 'left', background: _barColor),
        Cartesian(id: 'right', background: _lineColor),
      ],
      composition: SpaceFlex(
        gap: 16,
        children: [
          FlexItem(composition: CoordComposition('left')),
          FlexItem(composition: CoordComposition('right'), ratio: 2),
        ],
      ),
    );
    await tester.pumpWidget(_widget(option, chart));
    await tester.pumpAndSettle();
    final left = await _capture(tester, () => chart.captureCoordPng('left'));
    final right = await _capture(tester, () => chart.captureCoordPng('right'));
    expect(left.size, const Size(88, 240));
    expect(right.size, const Size(176, 240));
    expect(left.pixelsOf(_barColor), hasLength(88 * 240));
    expect(right.pixelsOf(_lineColor), hasLength(176 * 240));

    await tester.pumpWidget(const fw.SizedBox());
    chart.dispose();
  });

  testWidgets('截图明确报告未绘制、无效参数与卸载', (tester) async {
    final provider = _DelayedData();
    final chart = ChartController();
    await expectLater(chart.capturePng(), throwsStateError);
    final option = ChartOption(
      marks: [
        PointMark<int>(
          dataProvider: provider,
          encoders: [Encoder.of(dim: Dim.x, accessor: (value, _) => value)],
          animation: AnimationSpec.none,
        ),
      ],
    );
    await tester.pumpWidget(_widget(option, chart));
    final beforePaint = expectLater(chart.capturePng(), throwsStateError);
    await tester.pump();
    await beforePaint;
    provider.ready.complete([1, 2]);
    await tester.pumpAndSettle();
    expect((await _capture(tester, chart.capturePng)).size, const Size(320, 240));

    await expectLater(chart.capturePng(pixelRatio: double.nan), throwsArgumentError);
    await expectLater(chart.capturePng(region: const Rect.fromLTWH(320, 240, 10, 10)), throwsArgumentError);
    await expectLater(chart.captureCoordPng('missing'), throwsArgumentError);
    await expectLater(chart.captureMarkPng('missing'), throwsArgumentError);

    tester.binding.scheduleFrame();
    final duringUnmount = expectLater(chart.capturePng(), throwsStateError);
    await tester.pumpWidget(const fw.SizedBox());
    await duringUnmount;
    await expectLater(chart.capturePng(), throwsStateError);
    chart.dispose();
  });
}

Future<ChartController> _mountChart(WidgetTester tester) async {
  final chart = ChartController();
  const rows = [(0, 2, 8), (1, 4, 7), (2, 2, 6), (3, 3, 8), (4, 2, 7)];
  final option = ChartOption(
    padding: const fw.EdgeInsets.all(8),
    title: const ChartTitle(
      show: true,
      text: 'Export',
      decoration: fw.BoxDecoration(color: _titleColor),
    ),
    coord: [Cartesian(id: 'sales')],
    marks: [
      IntervalMark<(int, int, int)>(
        id: 'bars',
        dataProvider: ConstDataProvider(rows),
        backgroundColor: _markBackground,
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (value, _) => value.$1),
          Encoder.of(dim: Dim.y, accessor: (value, _) => value.$2),
          Encoder.valueOf(dim: Dim.style, value: _barColor),
        ],
      ),
      LineMark<(int, int, int)>(
        id: 'line',
        dataProvider: ConstDataProvider(rows),
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (value, _) => value.$1),
          Encoder.of(dim: Dim.y, accessor: (value, _) => value.$3),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: _lineColor, strokeWidth: 5),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(_widget(option, chart));
  await tester.pumpAndSettle();
  return chart;
}

fw.Widget _widget(ChartOption option, ChartController chart) => fw.Directionality(
  textDirection: TextDirection.ltr,
  child: fw.Center(
    child: fw.SizedBox(width: 320, height: 240, child: Chart(option, controller: chart)),
  ),
);

Future<_Pixels> _capture(WidgetTester tester, Future<Uint8List> Function() capture) async {
  final pixels = await tester.runAsync(() async {
    final codec = await instantiateImageCodec(await capture());
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final data = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
        return _Pixels(Size(image.width.toDouble(), image.height.toDouble()), data);
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  });
  return pixels!;
}

class _Pixels {
  final Size size;
  final ByteData data;

  const _Pixels(this.size, this.data);

  List<int> pixelsOf(Color color) {
    final argb = color.toARGB32();
    final rgba = ((argb & 0xFFFFFF) << 8) | (argb >> 24);
    return [
      for (var offset = 0; offset < data.lengthInBytes; offset += 4)
        if (data.getUint32(offset) == rgba) offset ~/ 4,
    ];
  }
}

class _DelayedData extends DataProvider<int> {
  final ready = Completer<List<int>>();

  @override
  Future<List<int>> onBuildDataTable() => ready.future;
}
