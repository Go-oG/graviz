# graviz_graph

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_graph.dart)

用 `GraphMark<V, E>` 把节点和边绘制在 Graviz 图表中。`V` 是顶点数据类型，`E` 是边数据类型。布局决定节点和边的几何形状，交互负责拖拽、选择、路径高亮和视口聚焦。

<p align="center">
  <a href="../../examples/lib/src/examples/relationships/network/dagre.dart"><img src="../../examples/assets/previews/relationships/network/dagre.png" width="31%" alt="分层布局" title="分层布局 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/relationships/network/combo_combined.dart"><img src="../../examples/assets/previews/relationships/network/combo_combined.png" width="31%" alt="嵌套分组" title="嵌套分组 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/relationships/flow/sankey.dart"><img src="../../examples/assets/previews/relationships/flow/sankey.png" width="31%" alt="桑基图" title="桑基图 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_graph: ^0.0.1
```

## 选择布局

| 布局 | 适用场景 | 示例 |
| --- | --- | --- |
| `GSnakeLayout` · `GraphGridLayout` | 顺序流程与规则网格 | [蛇形图](../../examples/lib/src/examples/relationships/network/snake.dart) |
| `GCircularLayout` · `GConcentricLayout` · `GRadialLayout` | 按环或距离组织节点 | [径向布局](../../examples/lib/src/examples/relationships/network/radial.dart) |
| `GDagreTransform` | 有向依赖关系 | [分层图](../../examples/lib/src/examples/relationships/network/dagre.dart) |
| `GraphForceLayout` · `FruchtermanLayout` · `ForceAtlas2Layout` | 观察网络聚类和连通性 | [力导向图](../../examples/lib/src/examples/relationships/network/force/force_atlas2.dart) |
| `ComboCombinedLayout` | 组内和组间使用不同算法 | [分组图](../../examples/lib/src/examples/relationships/network/combo_combined.dart) |
| `SankeyLayout` · `ChordLayout` | 比较流量与迁移 | [桑基图](../../examples/lib/src/examples/relationships/flow/sankey.dart) |

从 `Graph` 构图时，为顶点和边分配稳定的 ID，用 `fromVid` 和 `toVid` 引用顶点。已有 JSON 时可用 `jsonGraphData`，默认读取 `nodes`、`links`，边的端点来自 `source` 和 `target`，权重来自 `value`。其他入口包括 `csvGraphData` 和 `GraphHttpDataProvider`。

[桑基图](../../examples/lib/src/examples/relationships/flow/sankey.dart)默认读取 `Edge.weight`，可用 `edgeWeightFun` 改变流量来源。需要比较类别间的双向流动时可参考[弦图](../../examples/lib/src/examples/relationships/flow/chord_diagram.dart)。

## 从蛇形布局开始

把 `Chart(snakeOption())` 放入有界容器，实际页面中可将 `snakeOption()` 的结果保存在 `State` 中。要直接运行带参数面板的版本，先在仓库根目录安装依赖，再从本包目录执行以下命令。

```sh
cd ../../examples
flutter run -t lib/src/examples/relationships/network/snake.dart
```

`GSnakeLayout` 默认按可见节点的顺序排列，首行从左向右，每行最多 5 个节点。
下面的示例把 0 到 15 顺次连起来，节点 5、10、15 分别在 4、9、14 的正下方。
布局只调整节点位置，连线由图中的边决定。

```dart
import 'package:flutter/painting.dart' show Color, EdgeInsets, Size, TextDirection;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

ChartOption snakeOption() {
  final graph = Graph<int, int>(
    vertices: [for (var i = 0; i < 16; i++) Vertex(id: '$i', data: i)],
  );
  for (var i = 1; i < 16; i++) {
    graph.addEdge(id: 'e$i', fromVid: '${i - 1}', toVid: '$i');
  }

  return ChartOption.custom(marks: [
    GraphMark<int, int>(
      dataProvider: ConstGraphDataProvider(graph),
      layout: GSnakeLayout(
        nodesPerRow: 5,
        firstRowDirection: TextDirection.ltr,
        fitMode: SnakeFitMode.auto,
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
        nodeSizeFun: (_) => const Size.square(22),
      ),
      encoders: [styleValue(const PaintStyle.fill(fillColor: Color(0xFF2185FF)))],
      edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFFBACDF0)),
      label: DataLabel.fixed<Vertex<int>>(
        formatter: (node) => node.id,
        position: LabelPosition.center,
        style: LabelStyle.text(color: const Color(0xFFFFFFFF), fontSize: 10),
      ),
    ),
  ]);
}
```

默认的 `SnakeFitMode.auto` 会铺满未指定间距的方向。例如设置 `rowSpacing: 40` 后，行间留白固定为 40 个逻辑像素，列间距随视图宽度调整。
要让首行从右边开始，可设 `firstRowDirection: TextDirection.rtl`。

| 配置 | 用法 |
| --- | --- |
| `nodesPerRow` | 指定每行上限，传入 `null` 时按可用宽度、节点尺寸和列间距自动换行 |
| `rowSpacing`、`columnSpacing` | 相邻单元格边缘之间的距离，非填充方向默认 24 |
| `fitMode` | `stretch` 铺满宽高，`fitWidth` 或 `fitHeight` 只铺满对应方向，`none` 保持间距，`contain` 等比调整两个方向的中心距。节点尺寸保持不变 |
| `verticalDirection` | 设为 `VerticalDirection.up` 从下向上排列 |
| `lastRowAlignment` | `SnakeLastRowAlign.start` 默认从转弯处接续。也可选 `center` 居中、`end` 靠行尾或 `spaceBetween` 均分整行 |
| `padding`、`alignment` | 用 `EdgeInsets` 设置内边距，用 `Alignment` 控制整体对齐，默认居中 |
| `nodeSizeFun`、`nodeSpaceFun` | 设置节点尺寸及四周留白，按包含留白后的最大宽、高统一行列尺寸 |
| `preventOverlap` | 设为 `true` 时优先避免重叠，空间不足时布局可超出视图 |
| `sort` | 为可见节点返回排序权重，按升序排列，原图的边保持不变 |

## 组合布局与嵌套分组

`ComboCombinedLayout` 参照 [AntV Layout v5](https://github.com/antvis/layout/tree/v5/src/algorithm/combo-combined) 从内向外排列分组。普通图可以直接用 `groupId` 提取每个节点的分组 ID，同 ID 的节点放在一起，返回 `null` 的节点留在最外层。

```dart
import 'package:graviz_graph/graviz_graph.dart';

final layout = ComboCombinedLayout<Map<String, Object>, int>(
  groupId: (node) => node.data?['team']?.toString(),
  outerLayout: GraphGridLayout<Map<String, Object>, int>(cols: 2, fullCanvas: false),
  layout: (id) => switch (id) {
    'sales' => GraphGridLayout<Map<String, Object>, int>(cols: 3, fullCanvas: false),
    'engineering' => FruchtermanLayout<Map<String, Object>, int>(seed: 7),
    _ => null,
  },
);
```

`outerLayout` 直接接收一个布局实例，负责排列顶层分组和未分组节点。`layout` 只接收非空的分组 ID，负责排列各组的直接成员。

`ComboCombinedLayout` 按分组 ID 缓存组内布局。重复布局时重新读取成员、尺寸和边，仍在使用的分组不会再次调用 `layout`。组消失、算法被替换或组合布局销毁时，会释放不再使用的实例。多个组或内外层共享的实例只释放一次。

运行时调用 `layout.replaceLayout('sales', FruchtermanLayout<Map<String, Object>, int>(seed: 7))` 可以单独切换一个组的算法。第一个参数传 `null` 表示最外层，第二个参数传 `null` 表示使用该层的默认算法。替换后调用 `option.requestLayout(markId)`，其余组会继续复用已有结果。分组移除后再出现时，由 `layout` 回调重新选择算法。完整示例见 [Combo Combined 组合布局](../../examples/lib/src/examples/relationships/network/combo_combined.dart)。

同一视图内，直接成员和投影边不变的组会复用子图、运行时、子视图及图元。成员权重、尺寸、间距和画布尺寸也不变时，直接复用上次的相对坐标和包围盒，跳过静态布局或动态迭代。最外层遵循同样的规则。组移动时，成员跟随组平移。仅改变组内边距时，会复用组内结果，用新的组框尺寸参与上层布局。

替换顶点对象、改变成员顺序或修改投影边的端点、顺序、方向、权重或数据引用时，只重建受影响的组。中途取消或失败的子布局会丢弃本组运行时。如果自定义子布局还依赖外部状态，或原地修改了影响布局的业务数据，可以调用 `layout.invalidateLayoutResult(groupId)`，让该组在下次布局时重算。传入 `null` 指定最外层。

`groupId` 自动创建的组只参与布局，不会向原图添加顶点。需要显示组框或嵌套分组时，可以在原图中添加 `isCombo: true` 的顶点，用 `parentId` 指向父组。自定义数据类型可以传入同名回调。配置了 `groupId` 时，普通节点按该回调分组，同名的显式组优先，组之间仍按 `parentId` 嵌套。

下面的两个组分别使用静态网格和动态力导向布局。最外层使用默认的带矩形碰撞检测的力布局。跨组边参与组间布局，绘制时仍连接原来的节点。

```dart
import 'dart:ui' show Color;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

typedef NodeData = Map<String, Object>;

GraphMark<NodeData, int> comboMark() {
  final graph = Graph<NodeData, int>(vertices: [
    Vertex(id: 'grid', data: {'isCombo': true}),
    Vertex(id: 'force', data: {'isCombo': true}),
    for (final id in ['a', 'b', 'c', 'd'])
      Vertex(id: id, data: {'parentId': 'grid'}),
    for (final id in ['e', 'f', 'g'])
      Vertex(id: id, data: {'parentId': 'force'}),
  ])
    ..addEdge(id: 'be', fromVid: 'b', toVid: 'e')
    ..addEdge(id: 'ef', fromVid: 'e', toVid: 'f')
    ..addEdge(id: 'fg', fromVid: 'f', toVid: 'g');

  bool isGroup(Vertex<NodeData> v) => v.data?['isCombo'] == true;
  return GraphMark<NodeData, int>(
    dataProvider: ConstGraphDataProvider(graph),
    layout: ComboCombinedLayout<NodeData, int>(
      comboPadding: 12,
      comboSpacing: 16,
      layout: (id) => switch (id) {
        'grid' => GraphGridLayout<NodeData, int>(cols: 2, fullCanvas: false),
        'force' => FruchtermanLayout<NodeData, int>(width: 120, height: 100, seed: 7),
        _ => null,
      },
    ),
    encoders: [
      shapeOf((Vertex<NodeData> v) => isGroup(v) ? ShapeSpec.rect : ShapeSpec.circle),
      styleOf((Vertex<NodeData> v) => isGroup(v)
          ? const PaintStyle.fill(fillColor: Color(0x202185FF))
          : const PaintStyle.fill(fillColor: Color(0xFF2185FF))),
    ],
  );
}
```

- 省略 `outerLayout` 时，最外层默认使用带矩形碰撞检测的 `GraphForceLayout`。省略 `layout` 或回调返回 `null` 时，组内默认使用 `GConcentricLayout`。
- 子布局通过 `nodeDragPosition` 提供节点中心。组内或外层动态布局每提交一帧，组合布局都会同步更新节点、组框和连线。每帧可包含多次迭代。如需观察每次迭代，可将对应子布局的 `maxFrameBudget` 设为 `Duration.zero`。
- 普通节点优先使用 `nodeSizeFun` 和编码尺寸，默认 20 × 20。非空组的尺寸由成员包围盒加上每侧 `comboPadding` 决定，默认每侧 10。空组尺寸为零。缺失或被过滤的父组下的可见节点会放到最外层。
- `nodeSpacing` 和 `comboSpacing` 只影响布局占位。普通节点宽高各增加 `nodeSpacing`，组宽高各增加 `comboSpacing / 2`。可通过 `nodeSpaceFun`、`comboSpaceFun`、`comboPaddingFun` 按节点设置。

## Fruchterman 力导向布局

`FruchtermanLayout` 按 [AntV Layout v5](https://github.com/antvis/layout/tree/v5/src/algorithm/fruchterman) 的规则计算节点间的斥力、沿边的引力和指向画布中心的重力。启用 `clustering` 后，各组节点还会向本组的质心靠拢。

```dart
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

GraphMark<String, int> fruchtermanMark() {
  final graph = Graph<String, int>(
    vertices: [
      for (var i = 0; i < 6; i++) Vertex(id: '$i', data: i < 3 ? 'A' : 'B'),
    ],
  );
  for (var i = 1; i < 6; i++) {
    graph.addEdge(id: 'e$i', fromVid: '${i - 1}', toVid: '$i');
  }
  return GraphMark<String, int>(
    dataProvider: ConstGraphDataProvider(graph),
    layout: FruchtermanLayout<String, int>(
      seed: 42,
      clustering: true,
      nodeClusterBy: (node) => node.data,
    ),
  );
}
```

- 默认使用视图宽高和中心，可通过 `width`、`height` 和 `center` 覆盖。初始坐标可用 `initialPosFun` 指定，`fixedPosFun` 用于固定节点。
- 节点数据为 Map 时，默认读取 `x`、`y`、`fx`、`fy` 和 `cluster`。设置 `dimensions: 3` 后还会读取 `z`、`fz`，画布显示 x、y 投影，深度可从 `FruchtermanLayoutAttr.z` 读取。
- 默认 `gravity: 10`、`clusterGravity: 10`、`speed: 5`，最多迭代 1000 轮。每轮逐对计算斥力，复杂度为 O(V² + E)。可用 `maxIterations` 限制轮数，或用 `minMovement` 配合 `distanceThresholdMode` 按最大、最小或平均位移提前停止。

## 拖拽和固定节点

将 `GNodePinInteraction` 加入图表交互即可启用节点拖拽和固定，`markId` 可用于限定目标 GraphMark。

```dart
import 'dart:ui' show Offset;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

final graph = Graph<int, int>(
  vertices: [Vertex(id: 'a'), Vertex(id: 'b')],
)..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');

final option = ChartOption(
  marks: [
    GraphMark<int, int>(
      id: 'network',
      layout: GraphForceLayout([LinkForce(), ManyBodyForce()]),
      dataProvider: ConstGraphDataProvider(graph),
    ),
  ],
  interactions: [GNodePinInteraction<int, int>(markId: 'network')],
);
```

拖拽保留指针按下时相对节点中心的偏移，支持视口缩放、平移及移出视图后的继续拖动，节点、标签和直线边的位置会一起刷新。

网格、环形和蛇形等内置矩形布局使用 `EdgeLineAttr` 根据节点位置生成直线边。自定义布局通过边属性的 `toShape` 创建几何，通过 `updateShapePosition` 刷新或重新构建。若只展示节点，给 `GraphMark` 设置 `drawEdge: false`。

`GraphForceLayout` 在按下时重新激活力模拟并固定当前节点，其他节点继续运动，释放或取消后恢复节点原有的 `fx`、`fy` 并按布局配置冷却。
使用 `OffsetLayoutAttr` 的普通布局以及 `ForceAtlas2Layout` 会暂停布局，释放后保留手动调整的位置。

自定义布局可重写 `GraphLayout.nodeDragPosition`、`startNodeDrag`、`dragNode` 和 `endNodeDrag` 接入自己的坐标和拖拽生命周期。
`nodeDragPosition` 使用视图内容坐标，返回 `null` 的节点不参与拖拽。
不再使用交互对象时调用其 `dispose()`，拖拽中的固定状态和光标也会一并清理。

`GNodeFollowPointerInteraction` 让指定 ID 的节点跟随图内指针，支持透明节点和空白区域触发，无需命中节点本身。将 `follow` 加入 `ChartOption.interactions`。

```dart
final follow = GNodeFollowPointerInteraction<int, int>(
  nodeId: 'a',
  markId: 'network',
  pinOnEnd: true,
);
```

鼠标悬停或主按钮、触摸按下后立即跟随，按下后可继续移出图表，其他指针不会接管当前跟随。
坐标转换包含视口缩放和平移，复用布局的节点拖拽接口，力布局中其他节点继续运动。
鼠标离开或抬起时默认恢复原有固定状态，`pinOnEnd: true` 会在正常结束后固定在最后位置。
取消、禁用、布局重建和交互销毁会释放临时跟随，不新增固定状态。
目标节点不存在或尚无布局位置时忽略输入，多个候选图重叠时优先选择绘制层级更高的图，层级相同时优先后注册的图。

## 命中检测与选择

以下示例沿用上一节的 `graph` 和导入。在交互回调中将图表事件的全局坐标传给 `handleGraphPoint`。

`GraphHitTester` 为图交互提供统一命中入口，支持按 `markId` 筛选，`hitTest` 返回首个命中，`hitTestAll` 返回全部命中。
绘制层级更高的视图优先，层级相同时后传入的视图优先，同一视图内节点优先，节点或边内部沿用视图的命中顺序。
结果通过 `GraphNodeHitResult` 和 `GraphEdgeHitResult` 区分节点与边，并携带 `view`、`runtime`、`element`、`globalPosition` 和 `localPosition`。
`localPosition` 为包含视口缩放和平移的内容坐标，保存结果后可通过 `isCurrent` 判断是否仍然有效。

`GSelectionModel` 绑定单个 Graph，可供多个交互共享，并通过 `addListener` / `removeListener` 订阅选择变化。
`selectedNodes` 和 `selectedEdges` 返回只读快照，布局重建不会清空选择。

```dart
final selection = GSelectionModel<int, int>(graph);
const hitTester = GraphHitTester<int, int>(markId: 'network');

void handleGraphPoint(Context context, Offset position) {
  final hit = hitTester.hitTest(context.viewManager.markViewMap.values, position);
  if (hit != null) {
    selection.selectHit(hit, additive: true);
  }
}

void updateSelection() {
  selection.replace(nodes: [graph.vertexOf('a')]);
  selection.add(edges: [graph.edgeOf('ab')]);
  selection.toggle(nodes: [graph.vertexOf('b')]);
  selection.remove(edges: [graph.edgeOf('ab')]);
  selection.clear();
}
```

选择操作按节点或边的 ID 去重，输入会解析为当前图的数据，不存在的 ID 会抛出 `ArgumentError` 且保留原选择。
每次有效操作只发送一次通知，集合没有变化时不通知。方法返回值表示选择是否发生变化。
`selectHit` 默认替换选择，`additive: true` 表示追加，会忽略其他 Graph 或已过期的命中。
修改 Graph 数据后调用 `selection.synchronize()`，移除已删除的选择并更新同 ID 的数据引用。
替换为另一个 Graph 时创建对应的选择模型，不再使用时调用 `selection.dispose()`。

## 组合邻居高亮、路径与聚焦

下面四种交互都使用公共命中器和 `markId` 筛选，传入选择模型时还会限定为该模型绑定的 Graph。
邻居和路径交互通过选择模型输出结果，可供外部 UI 或聚焦交互订阅。

```dart
final neighborsSelection = GSelectionModel<int, int>(graph);
final pathSelection = GSelectionModel<int, int>(graph);
final pins = GNodePinInteraction<int, int>(
  markId: 'network',
  enableDrag: true,
  pinOnDragEnd: true,
  toggleOnTap: false,
);
final neighbors = GNeighborsHighlightInteraction<int, int>(
  selection: neighborsSelection,
  markId: 'network',
  direction: GTraversalDir.both,
  hops: 2,
);
final paths = GPathHighlightInteraction<int, int>(
  selection: pathSelection,
  markId: 'network',
  algorithm: GraphPathAlg.dijkstra,
  direction: GTraversalDir.outgoing,
  useEdgeWeights: true,
);
final focus = GFocusInteraction<int, int>(
  selection: pathSelection,
  markId: 'network',
  events: const [TriggerEvent.doubleTap],
  padding: 24,
);
```

将 `[pins, neighbors, paths, focus]` 传入 `ChartOption.interactions` 即可组合使用。
双击事件需要设置 `gestureConfig: const GestureConfig(enableDoubleTap: true)`。
需要立即响应单击时可同时设置 `ignoreTapOnDoubleTap: false`。
邻居与路径使用各自的选择模型时可独立维护结果，共用模型时两者会更新同一份选择。

`GNeighborsHighlightInteraction` 默认悬停高亮，移开节点清理。配置 `events: const [TriggerEvent.tap]` 后使用点击，点击同一节点或背景清理。
`direction` 支持 `outgoing`、`incoming`、`both`，`hops` 表示最大跳数，零跳仅高亮自身。
无向边在任一方向下都可双向遍历，多跳结果包含扩展各层节点时遍历到的边。
可以调用 `highlightNode(node)` 和 `clear()` 控制高亮。

### 固定行为

`GNodePinInteraction` 的拖拽和固定行为由以下字段决定。

| 字段 | 默认值 | 行为 |
| --- | --- | --- |
| `enableDrag` | `true` | 是否允许拖拽节点 |
| `pinOnDragEnd` | `false` | 成功拖动并释放后是否保持固定，取消拖动不会新增固定 |
| `toggleOnTap` | `true` | 点击节点时切换固定状态 |

支持调用 `pinNode(node)`、`unpinNode(node)`、`togglePin(node)`、`isPinned(node)` 和 `releaseAll()`。
同一数据在多个视图中展示时可传入 `view` 指定目标，`releaseAll()` 释放当前作用范围内的所有固定节点。
固定位置可跨布局重建继承，支持普通坐标布局、`GraphForceLayout`、`GraphForceDirectedLayout`、`FruchtermanLayout` 和 `ForceAtlas2Layout`。
动态布局在显式固定或解除固定后重新运行，力导向布局的 `fixedPosFun` 预设也可由交互解除。
`GNodeDragInteraction` 保留兼容入口，复用同一实现并默认关闭点击固定。
交互销毁会取消正在进行的临时拖拽，已经确认的固定位置保留到显式解除。

### 视口聚焦

`GFocusInteraction` 默认点击节点聚焦，点击已选节点时适配所选子图，双击背景适配全图。
可以调用 `focusNode(node)`、`focusSelection()` 和 `fitAll()`，也可开启 `focusOnSelectionChange` 自动跟随选择变化。
聚焦计算包含节点、边和标签的当前边界，保留 `padding` 指定的屏幕边距，并遵循相机的最小和最大缩放限制。
全图适配不会修改布局或选择，空选择或尚未准备好几何时不调整视口。

### 路径查询

`GPathHighlightInteraction` 第一次点击设置起点，第二次点击设置终点，第三次点击重新选择起点，点击背景清理。
默认按边数求最短路径，`useEdgeWeights: true` 使用 `Edge.weight`，`edgeWeight` 回调可自定义代价且优先于该字段。
`algorithm` 直接选择 `dart_graph` 的路径算法，默认是 `GraphPathAlg.dijkstra`。

| `GraphPathAlg` | 对接的库接口 | 权重与计算范围 |
| --- | --- | --- |
| `dijkstra` | `shortestPathTo` | 非负权，查询起点到终点 |
| `aStar` | `aStar` | 非负权，支持 `heuristic` 启发函数 |
| `bellmanFord` | `shortestPathByBellmanFord` | 支持负权，检测起点可达的负权环 |
| `johnson` | `shortestPathsByJohnson` | 支持负权，检测全图负权环，每次查询会计算所有顶点对的路径 |

权重必须是有限数，Dijkstra 和 A* 要求非负权，Bellman-Ford 与 Johnson 遇到负权环时会抛出 `StateError`。
方向仍遵循 `GTraversalDir` 和每条边的有向属性，负权边被配置为双向遍历时会形成负权环。
A* 的 `heuristic(current, goal)` 接收原图节点，仅在选择 `aStar` 时调用，省略时使用零估计。
启发值必须有限，与实际代价使用同一尺度，终点估值为零且不高估剩余代价时才能保证最短路径。
查询使用独立的图与边权副本，返回的节点和边仍为原图对象，库算法的重赋权不会改变原图。
`findPath(start, end)` 仅查询，`showPath(start, end)` 同时更新选择与高亮，结果提供有序 `nodes`、`edges` 和总 `cost`。
不可达时路径为 `null`，保留两个端点的高亮，`clear()` 清理端点和选择。

高亮默认使用 Graviz 的 `NodeState.active` 和 `NodeState.inactive`，支持通过 `activeState`、`inactiveState` 配合自定义 `stateResolver` 调整样式。
布局重建后会重新应用高亮，交互销毁只撤销自身添加的状态，多个图高亮交互共用状态时不会互相清理。
不再使用时分别销毁交互和由调用方创建的选择模型。

## 许可证

[BSD-3-Clause](LICENSE)
