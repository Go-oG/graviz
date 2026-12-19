# graviz_svg

[简体中文](README.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_svg.dart)

Use `SvgShapeSpec` to place SVG icons at data points. Graviz encoders control position and size. The SVG supplies the paths and colors.

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_svg: ^0.0.1
```

## Mark points with inline SVG

Place `Chart(option)` in a widget with bounded width and height to see three blue diamonds. This example embeds the entire SVG in a string.

```dart
import 'package:flutter/painting.dart' show BoxFit;
import 'package:graviz/graviz.dart';
import 'package:graviz_svg/graviz_svg.dart';

final diamond = SvgShapeSpec.str(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
  '<path d="M12 1 L23 12 L12 23 L1 12 Z" fill="#1967d2"/>'
  '</svg>',
  fit: BoxFit.contain,
);

final option = ChartOption.single(
  mark: PointMark<int>(
    dataProvider: ConstDataProvider([12, 28, 18]),
    encoders: [
      xOf((value) => value),
      yOf((value) => value),
      ...sizeValue(24),
      shapeValue(diamond),
    ],
  ),
);
```

`shapeValue` gives every point the same symbol. To vary the icon by record, use `shapeOf((value) => value > 20 ? large : small)` with two existing `SvgShapeSpec` instances. `...sizeValue(24)` gives each symbol a 24 by 24 logical pixel box.

## Choose a source

| Constructor | Input | Use case |
| --- | --- | --- |
| `SvgShapeSpec.str` | `String` | Inline SVG markup |
| `SvgShapeSpec.assets` | `String` | An asset path declared under `flutter.assets` in `pubspec.yaml` |
| `SvgShapeSpec.memory` | `Uint8List` | SVG bytes already read or downloaded |
| `SvgShapeSpec.file` | `File` from `dart:io` | Local files on supported platforms |

## Color and scaling

Register `assets/pin.svg` in the app’s asset list. For SVG elements with `fill="currentColor"` or `stroke="currentColor"`, supply a theme and replace the shape encoder above with `shapeValue(icon)`.

```dart
import 'dart:ui' show Color;
import 'package:graviz_svg/graviz_svg.dart';

final icon = SvgShapeSpec.assets(
  'assets/pin.svg',
  theme: const SvgTheme(currentColor: Color(0xff00796b)),
);
```

- The package exports `SvgTheme` and `ColorMapper`. Pass a custom `colorMapper` to replace literal colors in the SVG.
- The default `BoxFit.contain` centers the full icon and preserves its aspect ratio. `BoxFit.cover` fills the box and clips overflow. Give the SVG `viewBox` and the mark positive dimensions.
- [SvgShape](lib/src/svg_shape.dart) hit-tests the rectangular box, including transparent margins. Trim excess whitespace in the SVG to bring the hover target closer to the artwork.
- For animated symbols, see [graviz_lottie](../graviz_lottie/README_en.md).

## License

[BSD-3-Clause](LICENSE)
