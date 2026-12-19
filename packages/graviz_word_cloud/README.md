# graviz_word_cloud

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_word_cloud.dart)

Lay out a pre-tokenized `List<WeightedWord>`. Choose `WordCloud` for a rectangle, `ShapeWordle` for a custom outline or `ShapeWordleLayout` to render directly in Graviz. Supply the tokens and weights from your application.

<p align="center">
  <a href="../../examples/lib/src/examples/charts/text/word_cloud.dart"><img src="../../examples/assets/previews/charts/text/word_cloud.png" width="46%" alt="Word cloud" title="Word cloud · View source"></a>
  <a href="../../examples/lib/src/examples/charts/text/shape_wordle.dart"><img src="../../examples/assets/previews/charts/text/shape_wordle.png" width="46%" alt="ShapeWordle" title="ShapeWordle · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_graph: ^0.0.1
  graviz_word_cloud: ^0.0.1
```

For standalone layout, only `graviz_word_cloud` is needed directly. The chart example also imports `graviz` and `graviz_graph`.

## Lay out a rectangular cloud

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

Call `final result = await buildCloud()` in a Flutter async callback. Draw the items in `result.success` and inspect `result.failed` for words that did not fit. If many words fail, increase the canvas size or reduce the maximum font size. See the [custom canvas example](../../examples/lib/src/examples/charts/text/word_cloud_canvas.dart).

## Use ShapeWordle in GraphMark

`ShapeWordleLayout<E>` extends `StaticGraphLayout`. Match `E` to the edge payload type and store a `WeightedWord` in each vertex. Distinct vertex IDs keep repeated words separate. Layout uses the view’s current dimensions and only the vertices visible after filtering.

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

Use `wordCloudMark(words)` in `ChartOption.custom(marks: [...])`. The layout accepts the `mask`, `fontScalar`, `angleGenerator` and `autoScale` options below. It writes size, rotation and position to `WordLayoutAttr`. Unplaced words and edges become `EmptyShape`.

## Fit words to a shape

`mask(x, y)` decides which pixels may contain words. Use a Flutter path, image pixels or a geometric predicate. Omitting the mask allows the full rectangle.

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

For a canvas-sized RGBA image, use `mask: (x, y) => rgba[(y * width + x) * 4 + 3] > 128` to select opaque pixels. For black-and-white images, test brightness instead.

- `layout` runs synchronously and checks bounds and collisions with rotated bounding rectangles.
- `layoutAsync` places core words on shape-aware spirals in each region, then fills gaps using regular spirals and glyph pixels. The 60 highest-weight words form the core by default. Transparent margins of filler words can overlap.
- `fontScalar` maps weight to a base size. With `autoScale: true`, the initial target for total text box area is 70% of the mask area. The layout can shrink all words and retry. Use `autoScale: false` to keep the mapped sizes.
- ShapeWordle starts with horizontal text. Set `angleGenerator` for rotation. Paint with the same style used during layout and `item.fontSize`. Rotate by `item.angle` radians around `Offset(item.x + item.width / 2, item.y + item.height / 2)` and center the text there.
- Blank words and nonpositive or nonfinite weights are skipped. Valid items appear in `success` or `failed`. `sourceIndex` refers to the original input, even when words repeat.

## Examples and algorithm

The [shape example](../../examples/lib/src/examples/charts/text/shape_wordle.dart) demonstrates masks, rotation and font controls. The [standard cloud](../../examples/lib/src/examples/charts/text/word_cloud.dart) loads weighted words from an asset.

The [implementation](lib/src/shape_wordle/) follows sections 4 and 5.1 of Wang et al., [ShapeWordle: Tailoring Wordles using Shape-aware Archimedean Spirals](https://doi.org/10.1109/TVCG.2019.2934783). It partitions a Euclidean distance field around local maxima and allocates words by area and weight. Region order is deterministic by default. If a word cannot fit its preferred region, the layout tries others.

## License

[BSD-3-Clause](LICENSE)
