import 'dart:io';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';
import 'package:graviz_word_cloud/src/word_cloud_layout.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('WordCloudTest');
    loader.addFont(
      File('../../examples/assets/fonts/NotoSansSC-VariableFont_wght.ttf').readAsBytes().then(ByteData.sublistView),
    );
    await loader.load();
  });

  test('实际字形布局保留无效输入后的原始索引及重复单词', () async {
    final cloud = WordCloud(
      const CanvasSize(500, 500),
      angleGenerator: AngleGenerator.degrees(0),
      fontScalar: const LinearFontScalar(20, 25),
    );
    final result = await cloud.layoutAsync(const [
      WeightedWord('', 1),
      WeightedWord('O', 1),
      WeightedWord('O', 1),
    ], textStyle: (_) => const TextStyle(fontFamily: 'WordCloudTest'));
    expect(result.success.map((item) => item.sourceIndex).toSet(), {1, 2});
    expect(result.success.every((item) => item.fontSize == 25 && item.angle == 0), isTrue);
    final raster = cloud.successWords.first.getCollisionRaster();
    var occupied = 0;
    for (var y = 0; y < raster.canvasSize.height; y++) {
      for (var x = 0; x < raster.canvasSize.width; x++) {
        if (!raster.isTransparent(x, y)) occupied++;
      }
    }
    expect(occupied, greaterThan(0));
    expect(occupied, lessThan(raster.canvasSize.width * raster.canvasSize.height));
  });

  test('相同文本/字号/样式复用字形位图', () async {
    Future<Object?> layoutBitmap() async {
      final cloud = WordCloud(
        const CanvasSize(500, 500),
        angleGenerator: AngleGenerator.degrees(0),
        fontScalar: const LinearFontScalar(20, 25),
      );
      await cloud.layoutAsync(const [
        WeightedWord('Same', 1),
      ], textStyle: (_) => const TextStyle(fontFamily: 'WordCloudTest'));
      expect(cloud.successWords, isNotEmpty);
      return cloud.successWords.first.bufferedImage;
    }

    final first = await layoutBitmap();
    final second = await layoutBitmap();
    expect(identical(first, second), isTrue);
  });
  test('旧视图销毁后词云仅提交最新排队布局', () async {
    final layout = WordCloudLayout(style: (_) => const LabelStyle(), angleGenerator: AngleGenerator.degrees(0));
    final oldView = _View();
    final oldRuntime = _Runtime('old');
    final skippedRuntime = _Runtime('skipped');
    final latestRuntime = _Runtime('latest');
    final callback = LayoutCallback(
      onRepaint: () {},
      onLayoutEnd: () {},
      onRebuildNodesShape: () {},
      onUpdateNodesShapePosition: null,
    );
    final first = layout.onLayout(oldView, oldRuntime, callback);
    layout.stopLayout();
    oldView.disposed = true;
    final skipped = layout.onLayout(_View(), skippedRuntime, callback);
    layout.stopLayout();
    var completed = false;
    final latest = layout.onLayout(_View(), latestRuntime, callback).then((_) => completed = true);
    await Future<void>.value();
    expect(completed, false);
    await Future.wait([first, skipped, latest]);
    expect(oldRuntime.attr.placed, false);
    expect(skippedRuntime.attr.placed, false);
    expect(latestRuntime.attr.placed, true);
    expect(latestRuntime.attr.right, greaterThan(latestRuntime.attr.left));
  });
}

class _View extends Fake implements CoreMarkView {
  bool disposed = false;
  @override
  bool get isDisposed => disposed;
  @override
  double get width => 500;
  @override
  double get height => 500;
}

class _Runtime extends Fake implements GraphLayoutRuntime<WeightedWord, Object, WordLayoutAttr, NoneLayoutAttr> {
  _Runtime(String text) : attr = WordLayoutAttr(WeightedWord(text, 1)) {
    vertexList = [Vertex<WeightedWord>(id: text, data: attr.word)];
  }
  final WordLayoutAttr attr;
  @override
  late final List<Vertex<WeightedWord>> vertexList;
  @override
  WordLayoutAttr attrOf(String id) => attr;
}
