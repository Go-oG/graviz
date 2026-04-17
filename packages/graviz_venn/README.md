# graviz_venn

`graviz_venn` provides a Dart/Flutter implementation of area-proportional
Venn/Euler diagram layout for the `graviz` package.

## Origin

The layout algorithm in this package is a reimplementation of Ben
Frederickson's Venn diagram work:

- Article: [Better Venn Diagrams](https://www.benfrederickson.com/better-venn-diagrams/)
- Original project: [benfred/venn.js](https://github.com/benfred/venn.js)
- Original author: Ben Frederickson

This package is not the original `venn.js` project. It ports and adapts the
layout algorithm for Dart/Flutter usage.

## Usage

Import the package and describe each set and intersection with `VennData`.
Single-item `sets` entries define circle sizes. Multi-item `sets` entries
define intersection sizes.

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

`layout()` returns one `VennResult` for each input `VennData` item. Each result
contains:

- `data`: the original `VennData`.
- `circles`: the positioned circles used by this area.
- `arcs`: boundary arcs for drawing the area path.
- `textCenter`: the suggested label position for the area.

For example, to read the positioned circles for the single-set areas:

```dart
for (final result in results.where((r) => r.data.sets.length == 1)) {
  final circle = result.circles.single;
  print('${result.data.sets.single}: '
      'x=${circle.x}, y=${circle.y}, radius=${circle.radius}');
}
```

The `width`, `height`, and `padding` arguments define the target layout box.
Missing pairwise intersections are treated as zero internally so omitted pairs
are laid out as disjoint when possible.

### Quick creation

`GravizVenn.create()` returns a `ShapeMark<VennData>` that calculates its regions
using the actual plot dimensions during layout. No width or height is needed, and
resizing the chart automatically recalculates the layout:

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

final mark = GravizVenn.create(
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

final option = ChartOption(marks: [mark]);
```

Pass `config` to customize `VennConfig`. ShapeMark options are forwarded, including
`xGetter`, `yGetter`, `coordId`, `expectedStyleType`, `id`, `dash`, `transforms`,
`tooltip`, `animation`, `backgroundColor`, `clip`, `label`, `lineStyle`, `tileCache`,
`shapeBuilder`, `stateResolver`, and `layoutTransform`.

The factory supplies `dataProvider` and a `VennMarkLayout` that generates region
shapes and pixel positions. Shape and position encoders are managed by this layout;
use `shapeBuilder` or the coordinate getters to customize them. Other encoders are
preserved, including a custom `Dim.label`. Encoders and coordinate getters receive
the original `VennData`, so use `data.sets` and `data.size` directly. A custom
`shapeBuilder` receives a `VennShapeSpec` containing the current `VennResult`.
Labels are shown only when `label` is provided. Supplying `layoutTransform`
replaces the automatic Venn layout. When changing source data, recreate the mark
or update its data provider.

### Render with ShapeMark

`VennResult.toPath()` returns a closed path for the set or intersection in layout
pixel coordinates. `bounds` is the path's bounding box. Empty intersections
produce an empty path.

Use `VennShapeSpec` to render each result through `ShapeMark`. Keep the result as
the original datum so styles, labels, and tooltips can access its `data`:

```dart
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

final mark = ShapeMark<VennResult>(
  dataProvider: ConstDataProvider(results),
  xGetter: (result, _) => Num.fixed(result.bounds.center.dx),
  yGetter: (result, _) => Num.fixed(result.bounds.center.dy),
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

final option = ChartOption(marks: [mark]);
```

The mark's x/y position anchors the region's bounding-box center. Its size comes
from the layout result; width/height encoders do not resize the region. Calculate
the layout with the available plot dimensions and recalculate when those dimensions
change. Draw single-set regions before their intersections when using opaque fills.

`VennShape` reuses graviz's fill, stroke, gradient, and dash rendering, with hit
testing against the actual intersection path. Center, inside, and follow labels
use `textCenter`; other label positions use the region's bounding box. Empty
regions become `EmptyShape` and do not generate labels. For direct shape usage,
`VennShape(result)` preserves layout coordinates, while its optional `center`
argument translates both the path and label anchor.

## License

This project is licensed under the BSD 3-Clause License. See [LICENSE](LICENSE).

The original `venn.js` project is licensed under the MIT License. Its copyright
and license notice is preserved in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
