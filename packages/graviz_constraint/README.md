# graviz_constraint

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_constraint.dart)

`graviz_constraint` 提供约束布局策略，通过 `layoutTransform` 接入 Graviz 的 `PointMark`、`RectMark` 等已有 Mark。布局负责创建和求解节点，原 Mark 负责图形、编码、样式、交互及渲染生命周期。

<p align="center">
  <a href="../../examples/lib/src/examples/views/space/constraint_layout.dart"><img src="../../examples/assets/previews/views/space/constraint_layout.png" width="46%" alt="约束布局与关键帧" title="约束布局与关键帧 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/views/space/motion_layout.dart"><img src="../../examples/assets/previews/views/space/motion_layout.png" width="46%" alt="布局过渡动画" title="布局过渡动画 · 查看源码"></a>
</p>

| 使用场景 | 入口 |
| --- | --- |
| 普通 Mark | `PointMark(layoutTransform: ConstraintLayout<Item>(...))` |
| 关系图 | `GraphMark(layout: GraphConstraintLayout(...))` |
| 独立求解坐标或测量容器 | `ConstraintLayout.solve`、`ConstraintLayout.measure` |
| 约束集过渡与关键帧 | `MotionLayout`、`MotionController`、`MotionScene` |
| 自动测量多个 Flutter 子组件 | `ConstraintPanel` 和 `ConstraintChild` |
| 按数据测量单个 Chart 的外层尺寸 | `ConstraintBox` |

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_constraint: ^0.0.1
```

## 定义布局数据

`ConstraintLayout<D extends ConstraintData>` 只接受 `D` 及其子类。业务数据继承 `ConstraintData` 并提供以下信息。

- `id`：唯一节点标识
- `intrinsicSize`：固有尺寸，默认 `Size.zero`
- `isVirtual`：是否仅参与计算，默认 `false`
- `configure(ConstraintNode node)`：配置布局创建的节点

布局先根据数据创建新节点，设置 `rawNode` 为原始业务对象，再调用 `configure`。每轮测量和布局都拥有独立的节点与求解变量，编码器和运行时查询继续使用原始业务数据。

## 将标题和内容上下排列

下面的标题距离左上角 16 个逻辑像素。内容位于标题下方，间隔 12，两侧各留 16。后面独立求解和动画示例复用本节的 `Item` 和导入。

```dart
import 'dart:ui' show Size;
import 'package:flutter/rendering.dart' show BoxConstraints;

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

final chart = Chart(ChartOption(marks: [mark], interactions: const []));
```

把 `chart` 放入宽高有界的父组件。形状由 Mark 决定，`PointMark` 默认绘制圆形，也可以指定 `ShapeSpec.rect` 或使用 `RectMark<Item>`。

## 测量内容与父容器

`solve(Size, Iterable<D>)` 返回子节点几何，`measure(Iterable<D>)` 同时返回父容器尺寸、子节点和测量不足标记。两者都只接受业务数据。

```dart
const layout = ConstraintLayout<Item>(
  parentWidthMode: SizeMode.wrap,
  parentHeightMode: SizeMode.wrap,
);
final result = layout.measure(
  data,
  constraints: const BoxConstraints(maxWidth: 400, maxHeight: 300),
);
final measuredSize = result.size;
final contentRect = result.nodes['content']!.rect;
```

父容器宽高独立支持 `SizeMode.fixed` 或 `SizeMode.wrap`，默认均为 fixed。fixed 轴使用有限的可用上限。wrap 轴可以无界测量，并遵守 `BoxConstraints` 的 min/max。内容超过上限后重新求解，另一轴随 ratio 或百分比尺寸重新计算。`widthMeasuredTooSmall` / `heightMeasuredTooSmall` 表示相应轴的测量不足。

要使 Flutter 外层也收缩，用 `ConstraintBox<D>` 包住图表。它的 `data` 与布局具有相同的类型限制。

```dart
import 'package:flutter/widgets.dart' as fw;

final widget = fw.Align(
  alignment: fw.Alignment.topLeft,
  child: ConstraintBox<Item>(
    data: data,
    child: chart,
  ),
);
```

`ConstraintBox` 默认双轴包裹，内部 Mark 的约束布局使用默认固定父尺寸，消费外层确定的最终宽高。Flutter 紧约束必须被遵守。`Align`、`Center` 等可提供允许收缩的松约束。数据变化后重新构建外层，内部图表通过数据源更新或 `requestLayout` 触发布局。

已有固定画布上的约束布局可以单独开启逻辑父容器 wrap，测量尺寸从 `ConstraintLayoutRuntime<D>.parentSize` 读取。原始数据对应的元素仍通过 `runtime.element(data)`、`runtime[data]` 查询。

## 辅助数据

用 `ConstraintHelper` 可以直接声明虚拟节点。业务节点通过 `node.leftToLeftOf('guide')` 引用下面的辅助线。也可自定义 `ConstraintData` 子类并将 `isVirtual` 设为 `true`。

```dart
const layoutWithGuide = ConstraintLayout<Item>(helpers: [
  ConstraintHelper(
    'guide',
    GuidelineConstraint(axis: AxisDir.vertical, mode: GuidelineMode.begin, value: 30),
  ),
]);
```

## Flow 自动换行

下面的标签行占满可用宽度，两端各留 12。缩小画布时标签自动换行，后面的内容可以直接连接到 `tags` 的底部。

```dart
final tags = ConstraintHelper(
  'tags',
  const FlowConstraint(
    nodes: ['a', 'b', 'c'],
    wrapMode: FlowWrapMode.chain,
    horizontalGap: 8,
    verticalGap: 6,
    horizontalStyle: ChainStyle.packed,
    horizontalBias: 0,
    verticalAlign: FlowAlign.center,
  ),
  configure: (n) => n
      .startToStartOf(constraintParent, margin: 12)
      .endToEndOf(constraintParent, margin: 12)
      .matchConstraintWidth()
      .topToTopOf(constraintParent, margin: 16),
);
final tagLayout = ConstraintLayout<Item>(helpers: [tags]);
const labels = [
  Item('a', Size(80, 24)),
  Item('b', Size(60, 24)),
  Item('c', Size(90, 24)),
];
final positions = tagLayout.solve(const Size(200, 160), labels);
```

示例中可用宽度为 176。`a` 和 `b` 排在第一行，`c` 换到第二行。两行加上行间距，`tags` 的高度为 54。

| `FlowWrapMode` | 排布方式 |
| --- | --- |
| `none` | 单行或单列，默认模式 |
| `chain` | 空间不足或达到 `maxElementsWrap` 时换行或换列，每行独立分配空间 |
| `aligned` | 所有行共用列宽，所有列共用行高，按最大成员尺寸对齐 |

- `axis: AxisDir.vertical` 从上向下排列，RTL 镜像水平位置。可分别指定两轴的 `ChainStyle`、偏移比例、间隔和对齐方式。内边距用 Flutter 的 `EdgeInsets`。
- 主轴尺寸确定时，`none` 和 `chain` 按成员权重为该轴的 `matchConstraint` 分配剩余空间，并遵守 min/max。网格和主轴包裹场景按内容测量这类成员。百分比以外层父容器为基准。
- `gone` 不占单元格，`invisible` 保留单元格。Flow 接管成员的定位，其他节点仍可引用成员或 Flow 本身。一个成员只能交给一个 Flow 或 Placeholder 管理，也不能再加入显式链。

## 切换约束、分组和占位

`ConstraintSet` 按节点 ID 提供覆盖配置。布局依次执行数据的 `configure`、基础集和当前集。可以把同一套配置传给 `ConstraintLayout`、`GraphConstraintLayout` 和 `ConstraintPanel`。

```dart
final expanded = ConstraintSet({
  'title': (n) => n.clearPosition().centerHorizontally().topToTopOf(constraintParent),
}, helpers: const [
  ConstraintHelper('details', GroupConstraint(nodes: ['content'])),
]);
final compact = ConstraintSet({
  'details': (n) => n.gone(),
  'title': (n) => n.clearAnchor(Anchor.centerX).startToStartOf(constraintParent),
}, base: expanded);

final compactLayout = ConstraintLayout<Item>(constraintSet: compact);
final compactNodes = compactLayout.solve(const Size(320, 120), data);
```

- 同一源锚点后声明的连接覆盖先前连接。改用另一类定位时可用 `clearAnchor`、`clearPosition(axis: AxisDir.horizontal)` 或 `clearPosition()`。圆形定位同时影响两轴，清除任一轴时会一起移除。`clearConstraints()` 重置全部约束。
- `GroupConstraint` 把组的可见性传给成员。多个组命中同一节点时最后声明的组生效。隐藏的节点和关联边不进入 Graviz 的绘制列表。`goneMargin` 根据组处理后的可见性计算。
- `PlaceholderConstraint(contentId: 'content')` 把内容移到占位符，默认按内容的固定尺寸或固有尺寸包裹。可在占位符上指定宽高、锚点和偏移。引用内容 ID 或占位符 ID 均可得到最终位置。省略 `contentId` 时默认 `invisible`，可用 `emptyVisibility: Visibility.gone` 收起。
- 约束集里没有匹配节点的覆盖项会被跳过。辅助对象的成员和锚点必须存在，且业务节点和辅助节点的 ID 必须全局唯一。继承基础集后，用覆盖项修改原辅助对象，避免重复定义同名节点。

## Flutter 子组件自动测量

`ConstraintPanel` 用 Flutter 子组件的测量结果作为固有尺寸。它会按求解后的宽度复测换行文本，并读取字母基线。可调用 `baselineOffset` 覆盖测量值。面板默认双轴包裹并继承 `Directionality`。

```dart
import 'package:flutter/widgets.dart' as fw;
import 'package:graviz_constraint/graviz_constraint.dart';

fw.Widget summary(bool collapsed) => ConstraintPanel(
  constraintSet: ConstraintSet({
    'details': (n) => collapsed ? n.gone() : n.visible(),
  }),
  helpers: const [
    ConstraintHelper('details', GroupConstraint(nodes: ['description'])),
  ],
  children: [
    const ConstraintChild(id: 'title', child: fw.Text('本月营收')),
    ConstraintChild(
      id: 'value',
      configure: (n) => n.startToEndOf('title', margin: 8).baselineToBaselineOf('title'),
      child: const fw.Text('¥ 12,800', style: fw.TextStyle(fontSize: 24)),
    ),
    ConstraintChild(
      id: 'description',
      configure: (n) => n.topToBottomOf('value', margin: 8).startToStartOf('title'),
      child: const fw.Text('较上月增长 8%'),
    ),
  ],
);
```

子组件按声明顺序绘制，点击从最上层开始检测。`invisible` 和 `gone` 都不绘制、不接收点击、不进入语义树。面板支持 `getDryLayout`，此时子组件也需要支持干布局。使用 `ConstraintBox` 包裹单个 Chart 的原有方式保持不变。

## MotionLayout 关键帧与过渡动画

在 `examples` 应用的「视图与布局 → 容器布局」下可以打开两个独立示例。

- [MotionLayout 过渡动画](../../examples/lib/src/examples/views/space/motion_layout.dart) 用 `MotionScene` 定义横排、竖排和环形。点击「50% 关键帧」查看横排与竖排之间的路径偏移、旋转、缩放和透明度变化，也可以拖动进度条、暂停和反放。
- [约束布局与关键帧](../../examples/lib/src/examples/views/space/constraint_layout.dart) 展示六套约束，还可以观察 Graviz 图形、关系图连线和 Flutter 标签如何共用一个控制器。

在仓库根目录运行 `flutter pub get` 后，可从本包目录启动 MotionLayout 示例。要启动另一个示例，将入口文件名换成 `constraint_layout.dart`。

```sh
cd ../../examples
flutter run -t lib/src/examples/views/space/motion_layout.dart
```

### 切换 ConstraintSet 自动播放

把 `ConstraintSet` 实例保存在 `State` 或其他可复用的位置。初次挂载直接显示指定状态。后续改换实例时，`MotionLayout` 自动从当前画面过渡到新布局。中途再次切换时，会保留当时的位置、尺寸和视觉属性。只有完成的过渡会触发 `onEnd`。

```dart
import 'package:flutter/widgets.dart' as fw;
import 'package:graviz_constraint/graviz_constraint.dart';

final left = ConstraintSet({
  'badge': (n) => n.clearPosition().startToStartOf(constraintParent, margin: 16).centerVertically(),
});
final right = ConstraintSet({
  'badge': (n) => n.clearPosition().endToEndOf(constraintParent, margin: 16).centerVertically(),
});

const keys = [
  MotionKeyframe(.5, targets: {
    'badge': MotionKey(translationY: -24, rotation: 20, scaleX: 1.2, scaleY: 1.2),
  }),
];

fw.Widget buildBadge(bool expanded) => fw.SizedBox(
  width: 320,
  height: 120,
  child: MotionLayout(
    constraintSet: expanded ? right : left,
    duration: const Duration(milliseconds: 480),
    curve: fw.Curves.easeInOut,
    keyframes: keys,
    children: const [
      ConstraintChild(id: 'badge', child: fw.Text('Graviz')),
    ],
  ),
);
```

### 控制播放和多状态场景

在带 `SingleTickerProviderStateMixin` 的 State 中创建控制器，销毁时调用 `controller.dispose()`。一个控制器可以同步多个视图，各自按自己的尺寸求解。受控面板使用 `MotionLayout.controlled(controller: controller, children: ...)`，也可直接给 `ConstraintPanel` 传入 `motion`。

```dart
final slide = MotionTransition(
  start: left,
  end: right,
  duration: const Duration(milliseconds: 480),
  curve: fw.Curves.easeInOut,
  keyframes: keys,
);

final scene = MotionScene(
  states: {
    'left': left,
    'right': right,
    'center': ConstraintSet({'badge': (n) => n.clearPosition().center()}),
  },
  transitions: [slide],
);

MotionController createController(fw.TickerProvider vsync) =>
    MotionController.forScene(vsync: vsync, scene: scene, initialState: 'left');
```

| 调用 | 行为 |
| --- | --- |
| `controller.transitionToState('center')` | 优先播放显式配置的方向，其次反放相反方向，未配置时使用场景默认时长和曲线 |
| `controller.transitionTo(nextSet)` | 从当前帧切换到任意新约束集，可同时传入时长、曲线和关键帧 |
| `controller.play(slide)` | 从指定过渡的起点重新播放 |
| `controller.progress = 0.4` | 停止当前播放，立即定位到 40% |
| `controller.animateTo(0.8)` | 从当前位置播放至 80% |
| `controller.stop()`、`forward()`、`reverse()` | 停住、沿当前轨道继续正放或反放 |
| `controller.animation` | 监听进度或播放状态，播放方法返回 Flutter 的 `TickerFuture` |

例如，按钮回调可以调用 `controller.transitionToState('right')`。场景里的过渡要引用 `states` 中相同的约束集实例。只用一组起终点时可直接创建 `MotionController(vsync: this, transition: slide)`，初始进度为 0。使用 `MotionController.at(vsync: this, constraintSet: left)` 可以从任意静止布局开始。

### 关键帧规则

- `MotionKeyframe` 的进度取值在 0 和 1 之间，起点和终点由过渡提供。时间点必须唯一，同一时间的多个节点写入同一个 `targets`。关键帧可以乱序声明。
- `MotionKeyframe(.4, constraintSet: middle)` 会独立求解完整中间布局，可以使用 Flow、Group、Placeholder、链和屏障。该帧还可用 `targets` 调整单个节点的轨迹或属性。辅助对象只参与约束求解，动画目标用实际内容的 ID。
- `MotionKey` 支持绝对位置 `left/top`、`width/height`、`translationX/Y`、顺时针角度 `rotation`、`scaleX/Y` 和 `opacity`。坐标和尺寸使用逻辑像素。位置按中心插值，旋转与缩放围绕中心。仅设置透明度的关键帧不会打断位置轨道。
- `percentX/Y` 可配合 `MotionPosition.deltaRelative` 分别按起终点的水平和垂直位移定位。`parentRelative` 以容器扣除节点尺寸后的可用距离定位。`pathRelative` 的 X 沿运动方向，Y 沿垂直方向，正 Y 对应屏幕坐标中的 `(-dy, dx)`。同一节点同一帧的百分比和绝对位置只能选一种。
- 每段使用抵达该关键帧的 `curve`，未设置时使用过渡曲线。透明度为零或缩放为零时隐藏内容。`invisible` 保留布局尺寸并淡出，`gone` 同时过渡到求解所得的零尺寸。
- 播放期间只在已求解的关键帧之间插值。锚点、基线和屏障等关系在求解帧成立。若途中也要经过某组精确约束，可增加中间 `constraintSet`。尺寸、内容或布局配置变化会重新测量。

### 在 Graviz 中使用

普通 Mark 的 `layoutTransform` 和关系图的 `layout` 都可以使用 `.animated(controller)`。每个 Mark 创建一个适配器，控制器可复用。切换状态无需重建 Chart。动画中的关系图会同步连线端点，并过滤隐藏顶点的关联边。

```dart
PointMark<Item> badgeMark(MotionController controller) => PointMark<Item>(
  dataProvider: ConstDataProvider(
    const [Item('badge', Size(60, 24))],
    idGetter: (item) => item.id,
  ),
  layoutTransform: const ConstraintLayout<Item>().animated(controller),
  encoders: const [],
  defaultShape: ShapeSpec.rect,
);

final timeline = const ConstraintLayout<Item>().resolveMotion(
  slide,
  const [Item('badge', Size(60, 24))],
  constraints: const BoxConstraints.tightFor(width: 320, height: 120),
);
final halfway = timeline.sample(.5)['badge'];
```

上例的 `resolveMotion` 先求解时间轴，之后可反复调用 `sample`。`halfway` 是进度到 50% 时的徽章状态。

数据的 `configure` 和基础布局配置先执行，再叠加各状态的约束。若已有定位与状态冲突，在状态中先调用 `clearPosition()`。保持业务 ID 稳定，使用 `gone()` 或 `invisible()` 表示进出场。节点数据和绘制样式由原 Mark 管理。外层 `ConstraintBox` 仍按静态数据测量，需要 Flutter 容器自身随进度变化时使用 `MotionLayout`。

## 布局能力

- 相对定位：left/right、top/bottom、start/end、center、baseline 和 circular positioning
- 尺寸：fixed、wrap、constrained wrap、match constraint、match parent、百分比、min/max 和 ratio
- 可见性：visible、invisible、gone 和 gone margin
- 辅助对象包括 Guideline、Barrier、Chain、Flow、Group 和 Placeholder
- 链：spread、spreadInside、packed、节点权重及 RTL 链头解析

`wrap` 使用数据的固有尺寸。`wrapWidth(constrained: true)` / `wrapHeight(constrained: true)` 在空间不足时允许收缩。缺少双侧锚点的 matchConstraint 在没有 ratio、百分比和链分配时使用固有尺寸并应用 min/max。

`gone` 不占尺寸，`invisible` 保留尺寸。Flow 和 Placeholder 以自身边界参与包裹，其他虚拟节点本身不撑大父容器。引用辅助线、屏障和链的实际内容仍参与测量。`node.wrapBehaviorInParent(WrapBehavior.skipped)` 适合不应撑大图表的浮层，也可设置 `horizontalOnly`、`verticalOnly` 或默认的 `included`。其他内容仍可引用这些节点。只有百分比或无固有尺寸的 matchConstraint 时，缺少独立尺寸来源的轴可能收缩为零，可设置父容器最小尺寸或子节点 min/max。

通过 `textDirection: TextDirection.rtl` 设置 RTL。竖向 Guideline 默认镜像，可在 `GuidelineConstraint` 中配置 `useRtl: false`。自动链可在链头配置 `horizontalChainStyle()` / `verticalChainStyle()`，在成员上配置 `horizontalWeight()` / `verticalWeight()`。

## 图布局与底层引擎

关系图在 `GraphMark(layout: GraphConstraintLayout(...))` 中使用 `configure(vertex, node)` 配置顶点。图布局的 `helpers` 参数接受底层节点模板，使用 `constraintSet.helpers` 可复用声明式辅助数据。图运行时父尺寸从 `ConstraintGraphLayoutRuntime.parentSize` 获取。

底层可直接使用 `ConstraintEngine`、`ConstraintNode.virtual('id').constrain(...)` 和已有的辅助对象构造器。节点原地更新后调用 `flush()` 重新求解。业务数据入口仍然要求 `ConstraintData`。

## 适用边界

本包使用 Dart 声明约束、关键帧和过渡。尚未实现 Android XML 解析、KeyCycle、KeyTimeCycle、KeyTrigger、OnSwipe 手势配置或 Group 的 elevation。可将 Flutter 的手势回调映射到控制器进度。Flow 的分行与 Flutter 内容复测需要迭代，避免让容器尺寸和成员尺寸循环依赖。无法稳定时会抛出 `StateError`，可为相关轴指定确定尺寸。

语义参考 Android 的 [ConstraintLayout](https://developer.android.com/reference/androidx/constraintlayout/widget/ConstraintLayout)、[Flow](https://developer.android.com/reference/androidx/constraintlayout/helper/widget/Flow)、[Group](https://developer.android.com/reference/androidx/constraintlayout/widget/Group)、[Placeholder](https://developer.android.com/reference/androidx/constraintlayout/widget/Placeholder)、[ConstraintSet](https://developer.android.com/reference/androidx/constraintlayout/widget/ConstraintSet) 和 [KeyPosition](https://developer.android.com/training/constraint-layout/motionlayout/ref/keyposition)。

## 许可证

[BSD-3-Clause](LICENSE)
