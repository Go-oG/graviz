# graviz_constraint

`graviz_constraint` 提供约束布局策略，通过 `layoutTransform` 接入 Graviz 的 `PointMark`、`RectMark` 等已有 Mark。布局负责创建和求解节点，原 Mark 负责图形、编码、样式、交互及渲染生命周期。

## 数据契约

`ConstraintLayout<D extends ConstraintData>` 只接受 `D` 及其子类。业务数据继承 `ConstraintData`，提供：

- `id`：唯一节点标识
- `intrinsicSize`：固有尺寸，默认 `Size.zero`
- `isVirtual`：是否仅参与计算，默认 `false`
- `configure(ConstraintNode node)`：配置布局创建的节点

不再使用 `toNode()`，也不接受直接传入的 `ConstraintNode`。布局先根据数据创建新节点，设置 `rawNode` 为原始业务对象，再调用 `configure`。每轮测量和布局都拥有独立的节点与求解变量，编码器和运行时查询继续使用原始业务数据。

## 使用

```dart
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_constraint/graviz_constraint.dart';

class Item extends ConstraintData {
  @override
  final String id;
  @override
  final Size intrinsicSize;
  final String? below;
  final bool fillWidth;

  const Item(this.id, this.intrinsicSize, {this.below, this.fillWidth = false});

  @override
  void configure(ConstraintNode node) {
    node.startToStartOf(constraintParent, margin: 16);
    final target = below;
    if (target == null) {
      node.topToTopOf(constraintParent, margin: 16);
    } else {
      node.topToBottomOf(target, margin: 12);
    }
    if (fillWidth) {
      node.endToEndOf(constraintParent, margin: 16).matchConstraintWidth();
    }
  }
}

const data = [
  Item('title', Size(120, 32)),
  Item('content', Size(200, 80), below: 'title', fillWidth: true),
];

final mark = PointMark<Item>(
  dataProvider: ConstDataProvider(data, idGetter: (item) => item.id),
  encoders: const [],
  layoutTransform: const ConstraintLayout<Item>(),
  defaultShape: ShapeSpec.rect,
  animation: null,
);

Chart(ChartOption(marks: [mark], interactions: const []));
```

形状由 Mark 决定，`PointMark` 默认绘制圆形，也可以指定 `ShapeSpec.rect` 或使用 `RectMark<Item>`。

## 独立测量与父容器 wrap_content

`solve(Size, Iterable<D>)` 返回子节点几何，`measure(Iterable<D>)` 同时返回父容器尺寸、子节点和测量不足标记。两者都只接受业务数据：

```dart
import 'package:flutter/rendering.dart' show BoxConstraints;

const layout = ConstraintLayout<Item>(
  parentWidthMode: SizeMode.wrap,
  parentHeightMode: SizeMode.wrap,
);
final result = layout.measure(
  data,
  constraints: const BoxConstraints(maxWidth: 400, maxHeight: 300),
);
print(result.size);
print(result.nodes['content']!.rect);
```

父容器宽高独立支持 `SizeMode.fixed` 或 `SizeMode.wrap`，默认均为 fixed。fixed 轴使用有限的可用上限；wrap 轴可以无界测量，并遵守 `BoxConstraints` 的 min/max。内容超过上限后重新求解，另一轴随 ratio 或百分比尺寸重新计算；`widthMeasuredTooSmall` / `heightMeasuredTooSmall` 表示相应轴的测量不足。

要使 Flutter 外层也收缩，用 `ConstraintBox<D>` 包住图表。它的 `data` 与布局具有相同的类型限制：

```dart
import 'package:flutter/widgets.dart' as fw;

final widget = fw.Align(
  alignment: fw.Alignment.topLeft,
  child: ConstraintBox<Item>(
    data: data,
    child: Chart(ChartOption(marks: [mark], interactions: const [])),
  ),
);
```

`ConstraintBox` 默认双轴包裹，内部 Mark 的约束布局使用默认固定父尺寸，消费外层确定的最终宽高。Flutter 紧约束必须被遵守；`Align`、`Center` 等可提供允许收缩的松约束。数据变化后重新构建外层，内部图表通过数据源更新或 `requestLayout` 触发布局。

已有固定画布上的约束布局可以单独开启逻辑父容器 wrap，测量尺寸从 `ConstraintLayoutRuntime<D>.parentSize` 读取。原始数据对应的元素仍通过 `runtime.element(data)`、`runtime[data]` 查询。

## 辅助数据

`helpers` 也只接收 `ConstraintData`。辅助数据可与业务数据属于不同子类，但节点仍统一由布局创建：

```dart
class Guide extends ConstraintData {
  const Guide();

  @override
  String get id => 'guide';

  @override
  bool get isVirtual => true;

  @override
  void configure(ConstraintNode node) {
    node.constrain(const GuidelineConstraint(
      axis: AxisDir.vertical,
      mode: GuidelineMode.begin,
      value: 30,
    ));
  }
}

const layoutWithGuide = ConstraintLayout<Item>(helpers: [Guide()]);
```

在业务数据的 `configure` 中使用 `node.leftToLeftOf('guide')` 即可引用该辅助线。相同方式可添加 `BarrierConstraint`、`ChainConstraint` 等声明式约束。

## 布局能力

- 相对定位：left/right、top/bottom、start/end、center、baseline 和 circular positioning
- 尺寸：fixed、wrap、constrained wrap、match constraint、match parent、百分比、min/max 和 ratio
- 可见性：visible、invisible、gone 和 gone margin
- 辅助对象：Guideline、Barrier 和 Chain
- 链：spread、spreadInside、packed、节点权重及 RTL 链头解析

`wrap` 使用数据的固有尺寸。`wrapWidth(constrained: true)` / `wrapHeight(constrained: true)` 在空间不足时允许收缩。缺少双侧锚点的 matchConstraint 在没有 ratio、百分比和链分配时使用固有尺寸并应用 min/max。

`gone` 和虚拟节点本身不撑大父容器，invisible 保留尺寸。引用辅助线、屏障和链的实际内容仍参与测量。只有百分比或无固有尺寸的 matchConstraint 时，缺少独立尺寸来源的轴可能收缩为零，可设置父容器最小尺寸或子节点 min/max。

通过 `textDirection: TextDirection.rtl` 设置 RTL；竖向 Guideline 默认镜像，可在 `GuidelineConstraint` 中配置 `useRtl: false`。自动链可在链头配置 `horizontalChainStyle()` / `verticalChainStyle()`，在成员上配置 `horizontalWeight()` / `verticalWeight()`。

## 图布局与底层引擎

关系图使用原有 `GraphMark` 的 `transformLayout: GraphConstraintLayout(...)`。图布局仍负责将顶点转换为内部节点，复用底层测量函数，而不再向业务数据布局传入原始节点。图运行时父尺寸可从 `ConstraintGraphLayoutRuntime.parentSize` 获取。

`ConstraintNode`、`ConstraintEngine` 及 helper builders 仍可用于直接操作底层引擎。这与 `ConstraintLayout<D>` 的业务数据入口分开；底层引擎节点不能作为该布局的数据源。

目前未提供 Flutter 子 Widget 自动测量、Flow、Group、Placeholder、ConstraintSet 或 MotionLayout。当前测试验证的是 Graviz 图形布局与渲染，不代表 Android 全部功能已逐项兼容。

语义参考 [Android ConstraintLayout 文档](https://developer.android.com/reference/androidx/constraintlayout/widget/ConstraintLayout) 和 [AndroidX 核心求解器源码](https://github.com/androidx/constraintlayout/tree/main/constraintlayout/core/src/main/java/androidx/constraintlayout/core/widgets)。
