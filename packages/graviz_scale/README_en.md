# graviz_scale

[简体中文](README.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_scale.dart)

Map numbers, dates and categories to positions, colors or other visual properties. The package supports inverse lookups, piecewise mappings, axis breaks and visible ticks, labels and bands.

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz_scale: ^0.0.1
  d_util: ^1.3.3
```

The zoom example imports `NormalizedRange` from `d_util`. If you only import `graviz_scale`, you can omit the direct dependency on `d_util`.

## Map and invert

`domain` and `range` are read-only snapshots of inputs and outputs. On scales that support `update`, recompute the mapping when the data or available space changes.

```dart
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  final x = LinearScale(domain: [0, 100], range: [0, 400], clamp: true);
  assert(x.map(25) == 100);
  assert(x.invert(200) == 50);
  assert(x.map(120) == 400);

  x.update(range: [400, 0]);
  assert(x.map(25) == 300);

  final categories = BandScale<String>(domain: ['Jan', 'Feb', 'Mar']);
  assert(categories.invert(0.45) == 'Feb');
  assert(categories.bandAt(1).center.value == 0.5);
}
```

## Choose a scale

| Data or task | Scale | Behavior |
| --- | --- | --- |
| Continuous numbers | `LinearScale`, `LogScale`, `PowScale`, `SqrtScale` | Ascending and descending domains. A log scale returns `unknown` for zero or values with the opposite sign to the domain |
| One-way interpolation | `SequentialScale`, `DivergingScale` | A diverging scale splits at a midpoint. Both reject nonempty `breaks`. Use `LinearScale` for axis breaks |
| Categories and positions | `OrdinalScale`, `BandScale`, `PointScale` | Keys use Dart equality and hash codes. Use `flex` for proportional band widths |
| Dates | `TimeScale` | `utc: true` aligns calendar boundaries in UTC. `outPadding` at each end is measured in time steps |
| Numeric bins | `ThresholdScale`, `QuantizeScale`, `QuantileScale` | Explicit thresholds, equal widths or sample quantiles. Inversion gives bin endpoints |
| Custom output | `InterpolatedScale<T>`, `PiecewiseScale<T>` | Supply `lerp` for the output type |

`QuantileScale` discards nonfinite samples. Its `nice` option extends the tick range while quantiles still use the valid samples. On `QuantizeScale`, `nice` adjusts bin endpoints. Turning it off restores the input range. Both support changing `nice` and `tickCount` through `update`.

## Compute ticks while zooming

Use a normalized output range for the position axis. This example generates ticks for the visible interval from 40% to 50% of the full axis. Both `NormalizedRange` and the `TimeUnit` used by time scales come from `d_util`.

```dart
import 'package:d_util/d_util.dart' show NormalizedRange;
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  final x = LinearScale(domain: [0, 1000]);
  final axis = x.computeShowData(AxisComputeOption(
    visibleRange: NormalizedRange.of(0.4, 0.5),
    splitCount: 5,
    includeBuffer: false,
  ));
  assert(axis.ticks.length == 6);
  assert(axis.ticks.first.value == 400);
}
```

The visible ticks are 400, 420, 440, 460, 480 and 500. Their positions still refer to the full domain.

`BandMode.cc` centers ticks and labels. `BandMode.cb` puts ticks on boundaries and labels at centers. `BandMode.bb` treats inputs as boundaries and inverts to the nearest one.

## Color and performance

`ColorScale` compiles its color ramp at construction. You can also compile an interpolator once and reuse the ramp in a drawing loop.

```dart
import 'dart:ui' show Color;
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  const colors = [Color(0xff203040), Color(0xff50b4b0), Color(0xffffcc79)];
  final ramp = const LabInterpolator().compile(colors);
  final color = ramp(0.35);
  assert((ramp.invert(color) - 0.35).abs() < 0.001);
}
```

The default interpolates in the selected color space. Pass `lutSize: 256` or `lutSize: 512` to precompute samples and interpolate adjacent samples in RGB. For cyclic or discrete ramps, several inputs may yield one color, so inversion returns an approximate match.

## Use with a chart

With [graviz](../graviz/README_en.md#scalespec), pass a `ScaleSpec` to an encoder and let the chart infer a scale from the data. Use this package directly for custom painting or gesture calculations. `BandScale` gives you bar widths and centers. `PointScale` is useful for discrete line positions.

## Verification

Run `flutter test` in this package directory. Use `flutter test --platform chrome` for web coverage and `flutter test -r expanded benchmark/scale_benchmark.dart` for microbenchmarks.

## License

[BSD-3-Clause](LICENSE)
