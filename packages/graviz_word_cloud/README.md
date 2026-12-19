# graviz_word_cloud

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_word_cloud.dart)

将已分词并计算好权重的 `List<WeightedWord>` 排成词云。普通矩形用 `WordCloud`，需要限制轮廓用 `ShapeWordle`，要直接接入 Graviz 图表用 `ShapeWordleLayout`。分词和词频统计由应用完成。

<p align="center">
  <a href="../../examples/lib/src/examples/charts/text/word_cloud.dart"><img src="../../examples/assets/previews/charts/text/word_cloud.png" width="46%" alt="词云图" title="词云图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/charts/text/shape_wordle.dart"><img src="../../examples/assets/previews/charts/text/shape_wordle.png" width="46%" alt="形状词云" title="形状词云 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_graph: ^0.0.1
  graviz_word_cloud: ^0.0.1
```

只计算位置时，直接依赖 `graviz_word_cloud` 即可。下面的图表示例还使用了 `graviz` 和 `graviz_graph`。

## 计算矩形词云

```dart
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

const words = [
  WeightedWord('Flutter', 18),
  WeightedWord('Dart', 12),
  WeightedWord('Graviz', 8),
];

Future<WordCloudResult> buildCloud() {
  final cloud = WordCloud(
    const CanvasSize(480, 360),
    fontScalar: const LinearFontScalar(14, 42),
    padding: 2,
  );
  return cloud.layoutAsync(words);
}
```

在 Flutter 异步回调中调用 `final result = await buildCloud()`。遍历 `result.success` 绘制已放置的词，通过 `result.failed` 检查空间不足等原因导致的失败。放置失败较多时，可增大画布或调小字号上限。参见[自定义画布示例](../../examples/lib/src/examples/charts/text/word_cloud_canvas.dart)。

## 在 GraphMark 中使用 ShapeWordle

`ShapeWordleLayout<E>` 继承 `StaticGraphLayout`，其中 `E` 与图的边数据类型一致。每个顶点的 `data` 是一个 `WeightedWord`，用独立的顶点 ID 区分同名词。布局使用当前视图的尺寸，只处理过滤后可见的顶点。

```dart
import 'package:flutter/painting.dart' show Color;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

GraphMark<WeightedWord, Object> wordCloudMark(List<WeightedWord> words) {
  final graph = Graph<WeightedWord, Object>(
    vertices: [
      for (var i = 0; i < words.length; i++) Vertex(id: 'word-$i', data: words[i]),
    ],
  );
  return GraphMark<WeightedWord, Object>(
    dataProvider: ConstGraphDataProvider(graph),
    drawEdge: false,
    layout: ShapeWordleLayout<Object>(
      coreWordCount: 30,
      padding: 1,
      style: (word) => LabelStyle.text(
        color: word.weight > 10 ? const Color(0xffb32148) : const Color(0xff234e87),
      ),
    ),
  );
}
```

把 `wordCloudMark(words)` 放进 `ChartOption.custom(marks: [...])`。可使用下文相同的 `mask`、`fontScalar`、`angleGenerator` 和 `autoScale` 选项。布局将字号、旋转和位置写入 `WordLayoutAttr`，未放置的词和边显示为 `EmptyShape`。

## ShapeWordle 形状词云

`mask(x, y)` 指定画布内可以放词的像素。可以传入 Flutter 路径、图片像素或几何公式的判断函数。省略 `mask` 时使用整个矩形画布。

```dart
import 'package:flutter/painting.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

Future<WordCloudResult> layoutWords(List<WeightedWord> words) {
  final path = Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(const Rect.fromLTWH(0, 0, 480, 360))
    ..addOval(const Rect.fromLTWH(170, 130, 140, 100));

  final cloud = ShapeWordle(
    const CanvasSize(480, 360),
    mask: (x, y) => path.contains(Offset(x + 0.5, y + 0.5)),
    coreWordCount: 30,
    padding: 1,
  );

  return cloud.layoutAsync(
    words,
    textStyle: (index) => TextStyle(
      fontWeight: words[index].weight > 10 ? FontWeight.bold : FontWeight.normal,
    ),
  );
}
```

对于与画布等大的 RGBA 图片，可以用 `mask: (x, y) => rgba[(y * width + x) * 4 + 3] > 128` 选取不透明区域。黑白图片可改为判断亮度。

- `layout` 同步计算，使用旋转后的外接矩形检查边界和碰撞。
- `layoutAsync` 先在各分区用形状感知螺旋放置核心词，再用普通螺旋和实际字形像素填充边缘词。默认按权重选前 60 个词作为核心词。边缘词的透明空白可以相互重叠。
- `fontScalar` 映射基础字号。默认 `autoScale: true` 按形状面积的 70% 估算总文字框面积，空间不足时统一缩小重排。指定 `autoScale: false` 可以固定映射得到的字号。
- 默认水平排版。可传入 `angleGenerator` 控制旋转。绘制时使用与布局相同的样式，将字号设置为 `item.fontSize`，以 `Offset(item.x + item.width / 2, item.y + item.height / 2)` 为中心旋转 `item.angle` 弧度并居中绘制。
- 空白词、非正权重和非有限权重会被跳过。有效词分别出现在 `result.success` 或 `result.failed` 中，`sourceIndex` 对应原始列表索引，重复词独立参与布局。

## 示例与算法来源

[形状词云](../../examples/lib/src/examples/charts/text/shape_wordle.dart)演示了遮罩、旋转和字号控制。[普通词云](../../examples/lib/src/examples/charts/text/word_cloud.dart)展示了如何加载词频数据。

算法依据为 Wang 等人的 [ShapeWordle: Tailoring Wordles using Shape-aware Archimedean Spirals](https://doi.org/10.1109/TVCG.2019.2934783) 第 4 节和第 5.1 节。实现位于 [lib/src/shape_wordle](lib/src/shape_wordle/)，使用欧氏距离场的局部极大值分区，按面积和权重分配词。默认使用确定性的分区顺序，首选分区空间不足时会尝试其他分区。

## 许可证

[BSD-3-Clause](LICENSE)
