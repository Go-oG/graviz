# graviz_lottie

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_lottie.dart)

Use a Lottie animation as a Graviz symbol to highlight a category or threshold. The [full example](../../examples/lib/src/examples/animation/lottie/lottie.dart) overlays an animated point on a bar chart in the same coordinate system.

<p align="center">
  <a href="../../examples/lib/src/examples/animation/lottie/lottie.dart"><img src="../../examples/assets/previews/animation/lottie/lottie.gif" width="420" alt="Lottie animation over bars" title="Lottie animation over bars · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_lottie: ^0.0.1
```

## Animate a data point

Save an animation as `assets/animations/lottie.json` and register it in your app’s `pubspec.yaml`. The [gallery](../../examples/pubspec.yaml) already registers the entire animation directory.

```yaml
flutter:
  assets:
    - assets/animations/lottie.json
```

Place `Chart(option)` in a bounded container. The animation appears at y = 250 for the `Strategy` category. `...sizeValue(96)` sets the bounds of the animation.

```dart
import 'package:graviz/graviz.dart';
import 'package:graviz_lottie/graviz_lottie.dart';

final marker = LottieShapeSpec.assets('assets/animations/lottie.json');

final option = ChartOption.single(
  mark: PointMark<String>(
    dataProvider: ConstDataProvider(['Strategy']),
    encoders: [
      xOf((genre) => genre),
      yOf((_) => 250),
      ...sizeValue(96),
      shapeValue(marker),
    ],
    animation: AnimationSpec.none,
    shapeBuilder: lottieShapeBuilder,
  ),
);
```

`AnimationSpec.none` disables the point mark’s transition. The Lottie animation still plays using its own duration. When layering it over another mark, match the category and coordinate system and leave enough space around the symbol.

## Load and reuse animations

| Constructor | Input |
| --- | --- |
| `LottieShapeSpec.assets` | Flutter asset path |
| `LottieShapeSpec.file` | A `File` from `dart:io` on platforms with local file access |
| `LottieShapeSpec.network` | Animation URL string |
| `LottieShapeSpec.memory` | `ByteData` from `dart:typed_data` |

- Reuse one `LottieShapeSpec` instance across points to share the decoded composition. Call `await marker.load()` in an async function to preload it and handle errors. After a failed load, the next call retries.
- For an existing `Uint8List bytes`, use `ByteData.sublistView(bytes)` to pass the correct byte range to `memory`.
- [lottieShapeBuilder](lib/src/shape_builder.dart) creates a [LottieShape](lib/src/lottie_shape.dart) from the mark’s rectangle and the composition duration. Each shape tracks its own progress and uses its full rectangle for hit testing.
- If a symbol is missing, check the path, filename case and indentation under `flutter.assets`, then check the symbol dimensions and plot clipping.

## License

[BSD-3-Clause](LICENSE)
