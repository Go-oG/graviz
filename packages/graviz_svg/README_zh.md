# graviz_svg

**简体中文** · [English](README.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_svg.dart)

用 `SvgShapeSpec` 将 SVG 图标画在数据点上。位置和尺寸由 Graviz 编码器决定，图标的路径和配色来自 SVG。

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_svg: ^0.0.1
```

## 用内联 SVG 标记数据点

把 `Chart(option)` 放入有明确宽高的父组件，即可看到三个蓝色菱形。此例直接使用字符串，无需准备资源文件。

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

`shapeValue` 让所有点使用同一个图形。需要按记录选择图标时，可改用 `shapeOf((value) => value > 20 ? large : small)`，其中 `large` 和 `small` 是预先创建的 `SvgShapeSpec`。`...sizeValue(24)` 将每个图元的宽高设为 24 个逻辑像素。

## 选择输入源

| 构造函数 | 输入 | 适用场景 |
| --- | --- | --- |
| `SvgShapeSpec.str` | `String` | 内联 SVG 源码 |
| `SvgShapeSpec.assets` | `String` | 在 `pubspec.yaml` 的 `flutter.assets` 中声明的资源路径 |
| `SvgShapeSpec.memory` | `Uint8List` | 已读取或下载的 SVG 字节 |
| `SvgShapeSpec.file` | `dart:io` 的 `File` | 支持本地文件的运行平台 |

## 颜色与缩放

将 `assets/pin.svg` 加入应用的资源清单。若 SVG 使用 `fill="currentColor"` 或 `stroke="currentColor"`，可通过主题指定颜色，然后用 `shapeValue(icon)` 替换上例的图形编码。

```dart
import 'dart:ui' show Color;
import 'package:graviz_svg/graviz_svg.dart';

final icon = SvgShapeSpec.assets(
  'assets/pin.svg',
  theme: const SvgTheme(currentColor: Color(0xff00796b)),
);
```

- `SvgTheme` 和 `ColorMapper` 均由本包导出。需要替换文档中写死的颜色时，给构造函数传入自定义 `colorMapper`。
- `fit` 默认为 `BoxFit.contain`，等比居中显示完整图标。`BoxFit.cover` 铺满图元并裁掉超出边界的内容。SVG 的 `viewBox` 和图元尺寸都应有正的宽高。
- [SvgShape](lib/src/svg_shape.dart) 通过矩形边界做命中检测，透明留白也在命中范围内。裁去 SVG 自身多余的留白，可让悬停范围更贴近图案。
- 如需播放随时间变化的动画，参见 [graviz_lottie](../graviz_lottie/README_zh.md)。

## 许可证

[BSD-3-Clause](LICENSE)
