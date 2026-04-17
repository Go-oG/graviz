import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:examples/src/examples/interaction/catalog.dart';
import 'package:examples/src/examples/interaction/other/chart_capture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' show Chart;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('图表截图示例可以预览四种范围并保留 Mark 透明背景', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    expect(interactionCatalog.groups.expand((group) => group.items), contains(chartCaptureExample));
    expect(chartCaptureExample.sourceCode, contains('captureMarkPng'));

    await _mount(tester);
    final chart = find.byType(Chart);
    final chartSize = tester.getSize(chart);
    final full = await _export(tester);
    expect(full.width, (chartSize.width * 2).ceil());
    expect(full.height, (chartSize.height * 2).ceil());

    await _selectMode(tester, '指定矩形');
    await tester.dragFrom(tester.getTopLeft(chart) + const Offset(40, 50), const Offset(130, 50));
    await tester.pumpAndSettle();
    final region = await _export(tester);
    expect(region.width, closeTo(260, 1));
    expect(region.height, closeTo(100, 1));

    await _selectMode(tester, '指定 Coord');
    await _selectTarget(tester, '访问量');
    final coord = await _export(tester);
    expect(coord.height, lessThan(full.height));

    await tester.tap(find.text('仅绘图区'));
    await tester.pumpAndSettle();
    final plot = await _export(tester);
    expect(plot.width, lessThan(coord.width));
    expect(plot.height, lessThan(coord.height));

    await _selectMode(tester, '单个 Mark');
    await _selectTarget(tester, '访问量 · 折线');
    final mark = await _export(tester);
    expect(mark.width, plot.width);
    expect(mark.height, plot.height);
    expect(mark.cornerAlpha, 0);
    expect(find.text('访问量 · 折线 · ${mark.width} × ${mark.height} px'), findsOneWidget);
  });

  testWidgets('窄屏可切换模式并滚动到 PNG 预览', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 620);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await _mount(tester);
    await _selectMode(tester, '指定 Coord');
    expect(find.text('仅绘图区'), findsOneWidget);
    await tester.ensureVisible(find.text('PNG 预览'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Future<void> _mount(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Builder(builder: chartCaptureExample.builder!)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectMode(WidgetTester tester, String mode) async {
  await tester.tap(find.widgetWithText(ChoiceChip, mode));
  await tester.pumpAndSettle();
}

Future<void> _selectTarget(WidgetTester tester, String target) async {
  await tester.tap(find.byType(DropdownButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(target).last);
  await tester.pumpAndSettle();
}

typedef _Export = ({int width, int height, int cornerAlpha});

Future<_Export> _export(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, '生成 PNG');
  final result = await tester.runAsync(() async {
    await tester.tap(button);
    await tester.pump();
    for (var attempt = 0; attempt < 200; attempt++) {
      if (tester.widget<FilledButton>(button).onPressed != null) {
        final preview = tester.widget<Image>(find.byType(Image));
        final bytes = (preview.image as MemoryImage).bytes;
        final image = await decodeImageFromList(bytes);
        try {
          final ByteData rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          return (width: image.width, height: image.height, cornerAlpha: rgba.getUint8(3));
        } finally {
          image.dispose();
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
    }
    fail('PNG was not generated.');
  });
  return result!;
}
