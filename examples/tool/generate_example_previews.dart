import 'dart:io';

import 'package:examples/src/examples/index.dart';
import 'package:examples/src/model/example_source.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' as g;

import 'generate_algorithm_previews.dart' show loadFonts, pumpFor;

// 运行方式：flutter test --update-goldens tool/generate_example_previews.dart
// 渲染使用 PNG 预览图的示例，本地数据会在截图前完成加载

// 自绘坐标轴需要明确指定字体，避免测试环境使用方块字形
class _PreviewCoordBuilder implements g.CoordViewBuilder {
  @override
  g.CoordView? build(g.Context context, g.Coord config) {
    if (config is! g.Cartesian) return null;
    final axes = [...config.axisStyles];
    if (!axes.any((axis) => axis.scaleId == null && axis.isX)) axes.add(const g.AxisSpec.ofX());
    if (!axes.any((axis) => axis.scaleId == null && !axis.isX)) axes.add(const g.AxisSpec.ofY());
    return g.Cartesian(
      id: config.id,
      containLabel: config.containLabel,
      transposed: config.transposed,
      syncAxisTicks: config.syncAxisTicks,
      sliders: config.sliders,
      flingBehavior: config.flingBehavior,
      brush: config.brush,
      toolTip: config.toolTip,
      background: config.background,
      padding: config.padding,
      width: config.width,
      height: config.height,
      transform: config.transform,
      round: config.round,
      axisStyles: axes.map((axis) {
        final style = axis.label?.resolveStyle(context.option.theme);
        final buildAxis = axis.isX ? g.AxisSpec.ofX : g.AxisSpec.ofY;
        return buildAxis(
          scaleId: axis.scaleId,
          enable: axis.enable,
          title: axis.title,
          line: axis.line,
          label: style == null
              ? null
              : axis.label!.copyWith(
                  hideOverLap: true,
                  style: style.copyWith(
                    textStyle: style.textStyle.copyWith(fontFamily: 'NotoSansSC'),
                  ),
                ),
          tick: axis.tick,
          splitLine: axis.splitLine,
          splitArea: axis.splitArea,
          offset: axis.offset,
          align: axis.align,
          animation: axis.animation,
        );
      }).toList(),
    ).asCoordView(context);
  }
}

void main() {
  final items = buildExamples().expand((catalog) => catalog.groups).expand((group) => group.items).toList();

  final coordBuilder = _PreviewCoordBuilder();
  setUpAll(() async {
    await loadFonts();
    g.chartFactory.registerCoordBuilder(coordBuilder);
  });
  tearDownAll(() {
    g.chartFactory.unregisterCoordBuilder(coordBuilder);
  });

  test('所有已注册示例均提供预览图与可展示源码', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    for (final item in items) {
      expect(item.imgPath, isNotEmpty, reason: item.title);
      if (item.assetsImage.startsWith('assets/previews/')) {
        expect(assets, contains(item.assetsImage), reason: item.title);
      }
      expect(item.sourceCode, isNotEmpty, reason: item.title);
      expect(
        formatExampleSource(item.sourceCode, title: item.title),
        isNotEmpty,
        reason: item.title,
      );
    }
    stdout.writeln('已检查 ${items.length} 个示例的预览资源与源码');
  });

  for (final item in items.where(
    (item) =>
        item.imgPath.startsWith('assets/previews/') &&
        item.imgPath.endsWith('.png') &&
        !item.imgPath.startsWith('assets/previews/algorithms/'),
  )) {
    testWidgets('preview ${item.imgPath}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(960, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      if (item.option != null) {
        await tester.runAsync(() async {
          await Future.wait(item.option!.marks.map((mark) async => await mark.dataProvider.init()));
        });
      }
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'NotoSansSC'),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Builder(
              builder: (context) => item.builder?.call(context) ?? g.Chart(item.option!),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await pumpFor(tester, 2200);
      if (item.imgPath.endsWith('/shape_wordle.png')) {
        // 字形光栅化由引擎异步完成，推进测试时钟无法保证词云已经绘制。
        await waitForShapeWordle(tester);
      }
      if (item.imgPath.endsWith('/mds.png')) {
        // MDS 在独立 isolate 中计算布局，需要等待真实时间
        await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
        await pumpFor(tester, 1000);
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../${item.imgPath}'));
      await tester.pumpWidget(const SizedBox());
      // 等待已停止的迭代布局完成最后一次帧间回调
      await tester.pump(const Duration(milliseconds: 20));
    });
  }
}

Future<void> waitForShapeWordle(WidgetTester tester) async {
  for (var i = 0; i < 1000; i++) {
    final chart = tester.widgetList<g.Chart>(find.byType(g.Chart)).firstOrNull;
    final view = chart?.option.context?.viewManager.markViewMap.values.firstOrNull;
    if (view?.isKeyframeReady == true) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    await tester.pump();
  }
  fail('等待 ShapeWordle 布局超时');
}
