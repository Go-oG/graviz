# graviz_venn

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_venn.dart)

绘制面积与集合大小成比例的韦恩图和欧拉图。`vennMark` 会跟随绘图区大小调整布局。自己绘制或导出路径时，可直接调用 `VennLayout`。[完整示例](../../examples/lib/src/examples/charts/venn/venn.dart)使用了异步加载的数据。

<p align="center">
  <a href="../../examples/lib/src/examples/charts/venn/venn.dart"><img src="../../examples/assets/previews/charts/venn/venn.png" width="46%" alt="填充韦恩图" title="填充韦恩图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/charts/venn/venn_hollow.dart"><img src="../../examples/assets/previews/charts/venn/venn_hollow.png" width="46%" alt="空心韦恩图" title="空心韦恩图 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_venn: ^0.0.1
```

## 定义集合与交集

每个集合先提供一条只含自身名称的 `VennData`。`size` 表示集合总量，包含所有重叠部分。多名称记录表示这些集合的交集大小。例中 A 有 100 项，B 有 80 项，共有 30 项，因此只属于 A 的有 70 项。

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

把 `Chart(option)` 放入有界容器。`vennMark` 返回 `ShapeMark<VennData>`，绘图时根据实际宽高和 `padding` 计算区域。标签默认取集合名并用 `∩` 连接，传入 `label` 才显示。可用 `Dim.label` 自定义文本。

- 布局接管形状和位置编码。其余编码器以及 `xGetter`、`yGetter` 接收到的都是原始 `VennData`。`shapeBuilder` 收到的 `VennShapeSpec` 含当前区域的 `VennResult`。
- 可指定 `config`、`tooltip`、`animation`、`dash`、`clip`、`tileCache`、`stateResolver` 等选项。传入 `layoutTransform` 会替换默认布局。更新数据时可调用 `mark.dataProvider.setData(...)`。
- 缺省的两两交集按 0 参与计算。为每个交集中出现的名称提供单集合记录。多个圆未必能精确满足全部交集大小，布局会尽量减小误差。

## 获取区域几何

下面按宽 400、高 300、四周留白 16 个逻辑像素计算三个集合的布局。两两交集包含三者共同的部分。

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

每条输入按顺序对应一个 `VennResult`。`data` 保留原始记录，`circles` 包含相关圆的圆心和半径，`arcs` 描述区域边界，`textCenter` 是建议的标签位置。`toPath()` 返回闭合路径，`bounds` 给出包围盒。空交集的路径为空。

通过 `VennConfig` 调整 `maxIterations` 和 `restarts`，或传入 `initialLayout` 和 `lossFunction` 自定义初始布局和误差计算。

## 绘制预先计算的区域

将上面的 `results` 传给 `regionMark`，再将返回值加入 `ChartOption.custom` 的 `marks`。这里直接构造 `ShapeMark`，定位参数名为 `xFun` 和 `yFun`。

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

位置锚定区域包围盒中心，宽高编码不会改变区域大小。绘图区变化时应重新计算布局。使用不透明填充时，先绘制各个集合，再绘制交集。

`VennShape` 支持填充、描边、渐变和虚线，按交集路径命中。居中、内部及跟随标签使用 `textCenter`，其他位置按包围盒计算。空区域使用 `EmptyShape`，不生成标签。直接创建 `VennShape(result, center: ...)` 时，路径和标签锚点会一同平移。

## 来源与许可

本包用 Dart 重写并适配了 Ben Frederickson 在 [Better Venn Diagrams](https://www.benfrederickson.com/better-venn-diagrams/) 和 [venn.js](https://github.com/benfred/venn.js) 中介绍的算法。

本包采用 [BSD-3-Clause](LICENSE)。原项目的 MIT 许可证和版权声明见[第三方声明](THIRD_PARTY_NOTICES.md)。
