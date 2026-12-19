# graviz_scale

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_scale.dart)

将数值、时间或分类映射到图表位置、颜色和其他视觉属性。支持反向查询、分段映射、断轴，以及按可见区间计算刻度、标签和分隔带。

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz_scale: ^0.0.1
  d_util: ^1.3.3
```

缩放示例从 `d_util` 导入 `NormalizedRange`。如果只导入 `graviz_scale`，可以省略对 `d_util` 的直接依赖。

## 映射与反查

`domain` 和 `range` 分别是输入和输出的只读快照。支持更新的比例尺通过 `update` 重新计算映射，适合在数据或布局变化时调用。

```dart
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  final x = LinearScale(domain: [0, 100], range: [0, 400], clamp: true);
  assert(x.map(25) == 100);
  assert(x.invert(200) == 50);
  assert(x.map(120) == 400);

  x.update(range: [400, 0]);
  assert(x.map(25) == 300);

  final categories = BandScale<String>(domain: ['一月', '二月', '三月']);
  assert(categories.invert(0.45) == '二月');
  assert(categories.bandAt(1).center.value == 0.5);
}
```

## 选择比例尺

| 输入和用途 | 比例尺 | 行为 |
| --- | --- | --- |
| 连续数值 | `LinearScale`、`LogScale`、`PowScale`、`SqrtScale` | 支持升序和降序。对数输入为零或与域异号时返回 `unknown` |
| 单向数值插值 | `SequentialScale`、`DivergingScale` | 发散比例尺以中间值为分界。两者均拒绝非空的 `breaks`，断轴请用 `LinearScale` |
| 分类和位置 | `OrdinalScale`、`BandScale`、`PointScale` | 分类键按 Dart 的相等性和哈希值区分。带状比例尺可用 `flex` 设置相对宽度 |
| 时间 | `TimeScale` | `utc: true` 按 UTC 对齐日历边界。两端的 `outPadding` 以时间步数计 |
| 数值分箱 | `ThresholdScale`、`QuantizeScale`、`QuantileScale` | 分别使用指定阈值、等宽区间和样本分位数。反查返回分箱的两个端点 |
| 自定义输出 | `InterpolatedScale<T>`、`PiecewiseScale<T>` | 用 `lerp` 指定输出类型的插值方法 |

`QuantileScale` 会过滤非有限样本。它的 `nice` 只扩展刻度范围，分位阈值仍由原始有效样本计算。`QuantizeScale` 的 `nice` 会调整分箱端点，关闭后恢复输入范围。两者都能通过 `update` 更改 `nice` 和 `tickCount`。

## 缩放时计算坐标轴

位置轴使用归一化输出范围。下面只为全轴 40% 到 50% 的可见区域生成刻度。`NormalizedRange` 和时间比例尺使用的 `TimeUnit` 均来自 `d_util`。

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
  // 刻度为 400、420、440、460、480、500，位置仍按完整数据域计算
  assert(axis.ticks.length == 6);
  assert(axis.ticks.first.value == 400);
}
```

`BandMode.cc` 的刻度和标签都在带中心。`BandMode.cb` 将刻度放在边界，标签仍在中心。`BandMode.bb` 将输入视为边界点，反查返回最接近的边界。

## 颜色与性能

`ColorScale` 构造时预编译色标。也可以直接编译插值器，在绘制循环中复用同一个色带。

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

默认在所选颜色空间内插值。可选的 `lutSize: 256` 或 `lutSize: 512` 会预先采样，再用相邻样本做 RGB 线性插值。循环和离散色带可能有多个位置对应同一颜色，反查返回一个近似匹配。

## 与图表配合

使用 [graviz](../graviz/README.md#scalespec) 时，可在编码器中传入 `ScaleSpec`，由图表根据数据创建比例尺。要在自定义画布或手势回调中直接计算坐标，可像上例一样单独使用本包。柱形图可用 `BandScale` 获得带宽和中心，折线图若只需要离散点位可选 `PointScale`。

## 验证

在包目录运行 `flutter test`。使用 `flutter test --platform chrome` 检查 Web 端，使用 `flutter test -r expanded benchmark/scale_benchmark.dart` 运行微基准。

## 许可证

[BSD-3-Clause](LICENSE)
