# graviz_lottie

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_lottie.dart)

把 Lottie 动画用作 Graviz 图元。例如，在柱状图上方放置动画标记，突出某个类别或阈值。[完整示例](../../examples/lib/src/examples/animation/lottie/lottie.dart)演示了如何在同一坐标系叠加柱子和动画。

<p align="center">
  <a href="../../examples/lib/src/examples/animation/lottie/lottie.dart"><img src="../../examples/assets/previews/animation/lottie/lottie.gif" width="420" alt="柱形图上的 Lottie 动画" title="柱形图上的 Lottie 动画 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_lottie: ^0.0.1
```

## 在数据点上播放动画

将动画 JSON 保存为 `assets/animations/lottie.json`，在应用的 `pubspec.yaml` 中注册该文件。仓库的[示例应用](../../examples/pubspec.yaml)已注册整个动画目录。

```yaml
flutter:
  assets:
    - assets/animations/lottie.json
```

将下面的 `Chart(option)` 放进有界容器，动画会出现在 `Strategy` 对应的 y = 250 处。`...sizeValue(96)` 设置动画的显示区域。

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

`AnimationSpec.none` 关闭点标记的过渡动画。Lottie 图形仍按素材自身的时长播放。与其他图层叠加时，确保类别值和坐标系一致，并给动画边缘留出足够空间。

## 资源加载与复用

| 构造函数 | 输入 |
| --- | --- |
| `LottieShapeSpec.assets` | Flutter 资源路径 |
| `LottieShapeSpec.file` | 支持本地文件的平台上的 `dart:io` `File` |
| `LottieShapeSpec.network` | 动画 URL 字符串 |
| `LottieShapeSpec.memory` | `dart:typed_data` 中的 `ByteData` |

- 复用同一个 `LottieShapeSpec` 实例，可让多个点共享解析结果。可以在异步方法中调用 `await marker.load()` 预加载并处理异常。加载失败后，下次调用会重新尝试。
- `memory` 接收 `ByteData`。已有 `Uint8List bytes` 时，可传入 `ByteData.sublistView(bytes)`，保留原视图的范围。
- [lottieShapeBuilder](lib/src/shape_builder.dart) 使用标记的矩形边界和素材时长创建 [LottieShape](lib/src/lottie_shape.dart)。每个图形单独维护播放进度，命中检测覆盖整个矩形。
- 若素材未显示，先核对资源路径、文件大小写和 `flutter.assets` 缩进，再检查图元宽高和图表裁剪范围。

## 许可证

[BSD-3-Clause](LICENSE)
