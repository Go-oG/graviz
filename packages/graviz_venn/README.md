# graviz_venn

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_venn.dart)

Draw area-proportional Venn and Euler diagrams. Use `vennMark` for a responsive plot or call `VennLayout` directly to draw or export paths. The [gallery example](../../examples/lib/src/examples/charts/venn/venn.dart) loads data asynchronously.

<p align="center">
  <a href="../../examples/lib/src/examples/charts/venn/venn.dart"><img src="../../examples/assets/previews/charts/venn/venn.png" width="46%" alt="Filled Venn diagram" title="Filled Venn diagram · View source"></a>
  <a href="../../examples/lib/src/examples/charts/venn/venn_hollow.dart"><img src="../../examples/assets/previews/charts/venn/venn_hollow.png" width="46%" alt="Outlined Venn diagram" title="Outlined Venn diagram · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_venn: ^0.0.1
```

## Define sets and intersections

Supply one `VennData` record per individual set. Its `size` is the total including overlaps. A record with several names specifies their intersection. Here A has 100 members, B has 80 and 30 belong to both, leaving 70 in A alone.

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

final mark = vennMark(
  data: const [
    VennData(sets: ['A'], size: 100),
    VennData(sets: ['B'], size: 80),
    VennData(sets: ['A', 'B'], size: 30),
  ],
  padding: 16,
  encoders: [
    Encoder.of(
      dim: Dim.style,
      accessor: (data, index) => PaintStyle(
        fillColor: const [Color(0x553366cc), Color(0x55ee8844), Color(0x5555aa77)][index % 3],
      ),
    ),
  ],
  label: DataLabel(position: (_) => LabelPosition.center),
);

final option = ChartOption.custom(marks: [mark]);
```

Place `Chart(option)` in a bounded parent. `vennMark` returns a `ShapeMark<VennData>` that recalculates regions from the plot size and `padding` during layout. Provide `label` to display set names joined with `∩`. Supply a `Dim.label` encoder to customize the text.

- The layout owns shape and position encodings. Other encoders and the `xGetter` and `yGetter` callbacks receive the original `VennData`. A custom `shapeBuilder` receives a `VennShapeSpec` containing the current `VennResult`.
- Options include `config`, `tooltip`, `animation`, `dash`, `clip`, `tileCache` and `stateResolver`. Passing `layoutTransform` replaces the automatic layout. Update the source with `mark.dataProvider.setData(...)`.
- Missing pairwise overlaps default to zero. Define every set referenced by an intersection. Circles cannot always represent every requested overlap exactly, so the layout minimizes the error.

## Inspect region geometry

Fit three sets into a 400 by 300 box with 16 logical pixels of padding. Pairwise intersections include members shared by all three sets.

```dart
import 'package:graviz_venn/graviz_venn.dart';

final layout = VennLayout(VennConfig());

final results = layout.layout(
  const [
    VennData(sets: ['A'], size: 100),
    VennData(sets: ['B'], size: 80),
    VennData(sets: ['C'], size: 70),
    VennData(sets: ['A', 'B'], size: 30),
    VennData(sets: ['A', 'C'], size: 15),
    VennData(sets: ['B', 'C'], size: 10),
    VennData(sets: ['A', 'B', 'C'], size: 5),
  ],
  400,
  300,
  16,
);
```

Each input produces one `VennResult` in order. `data` holds the source record, `circles` gives the relevant centers and radii, `arcs` describes the boundary and `textCenter` suggests a label position. `toPath()` returns a closed path and `bounds` its bounding box. Empty intersections yield empty paths.

Adjust `maxIterations` and `restarts` in `VennConfig` or supply a custom `initialLayout` and `lossFunction`.

## Draw precomputed regions

Pass `results` from the previous example to `regionMark` and include the returned mark in `ChartOption.custom`. The direct `ShapeMark` constructor names its position callbacks `xFun` and `yFun`.

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

ShapeMark<VennResult> regionMark(List<VennResult> results) => ShapeMark<VennResult>(
  dataProvider: ConstDataProvider(results),
  xFun: (result, _) => Num.fixed(result.bounds.center.dx),
  yFun: (result, _) => Num.fixed(result.bounds.center.dy),
  encoders: [
    Encoder.of(dim: Dim.shape, accessor: (result, _) => VennShapeSpec(result)),
    Encoder.of(dim: Dim.label, accessor: (result, _) => result.data.sets.join(' ∩ ')),
    Encoder.of(
      dim: Dim.style,
      accessor: (result, index) => PaintStyle(
        fillColor: const [Color(0x553366cc), Color(0x55ee8844), Color(0x5555aa77)][index % 3],
        strokeColor: const Color(0xff555555),
        strokeWidth: 1,
      ),
    ),
  ],
  label: DataLabel(position: (_) => LabelPosition.center),
);
```

The position anchors the center of each bounding box. Width and height encoders leave region dimensions unchanged. Recalculate when the plot size changes. With opaque fills, draw individual sets before intersections.

`VennShape` supports fills, strokes, gradients and dashes and hit-tests the intersection path. Center, inside and follow labels use `textCenter`. Other positions use the bounding box. Empty regions become `EmptyShape` and omit labels. When constructing a shape directly, `VennShape(result, center: ...)` translates the path and label anchor together.

## Origin and license

This package adapts the algorithm described by Ben Frederickson in [Better Venn Diagrams](https://www.benfrederickson.com/better-venn-diagrams/) and [venn.js](https://github.com/benfred/venn.js) for Dart and Flutter.

The package uses [BSD-3-Clause](LICENSE). The original MIT license and copyright notice are preserved in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
