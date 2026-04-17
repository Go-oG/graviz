<!--
This README describes the package. If you publish this package to pub.dev,
this README's contents appear on the landing page for your package.

For information about how to write a good package README, see the guide for
[writing package pages](https://dart.dev/tools/pub/writing-package-pages).

For general information about developing packages, see the Dart guide for
[creating packages](https://dart.dev/guides/libraries/create-packages)
and the Flutter guide for
[developing packages and plugins](https://flutter.dev/to/develop-packages).
-->

TODO: Put a short description of the package here that helps potential users
know whether this package might be useful for them.

## Features

TODO: List what your package can do. Maybe include images, gifs, or videos.

## Getting started

TODO: List prerequisites and provide or point to information on how to
start using the package.

## Usage

TODO: Include short and useful examples for package users. Add longer examples
to `/example` folder.

将 `GraphNodePinInteraction` 加入图表交互即可启用节点拖拽和固定，`markId` 可用于限定目标 GraphMark

```dart
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

final graph = Graph<int, int>(
  vertices: [Vertex(id: 'a'), Vertex(id: 'b')],
)..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');

final option = ChartOption(
  coord: [CustomCoord()],
  marks: [
    GraphMark<int, int>(
      id: 'network',
      layout: GraphForceLayout([LinkForce(), ManyBodyForce()]),
      dataProvider: ConstGraphDataProvider(graph),
    ),
  ],
  interactions: [GraphNodePinInteraction<int, int>(markId: 'network')],
);
```

拖拽保留指针按下时相对节点中心的偏移，支持视口缩放、平移及移出视图后的继续拖动，节点、标签和直线边的位置会一起刷新

边的可视几何由布局属性的 `toShape` 定义，位置刷新由 `updateShapePosition` 或重新构建处理
网格、环形等只计算节点位置的布局不会根据节点坐标自动补线，即使原始 Graph 含有用于排序或计算的边
自定义布局需要显示连线时，应显式提供对应的边几何；`GraphForceLayout` 等已有连线实现继续使用各自的布局属性

`GraphForceLayout` 在按下时重新激活力模拟并固定当前节点，其他节点继续运动，释放或取消后恢复节点原有的 `fx`、`fy` 并按布局配置冷却
使用 `OffsetLayoutAttr` 的普通布局以及 `ForceAtlas2Layout` 会暂停布局，释放后保留手动调整的位置

自定义布局可重写 `GraphLayout.nodeDragPosition`、`startNodeDrag`、`dragNode` 和 `endNodeDrag` 接入自己的坐标和拖拽生命周期
`nodeDragPosition` 使用视图内容坐标，返回 `null` 的节点不参与拖拽
不再使用交互对象时调用其 `dispose()`，拖拽中的固定状态和光标也会一并清理

`GraphNodeFollowPointerInteraction` 让指定 ID 的节点跟随图内指针，支持透明节点和空白区域触发，无需命中节点本身

```dart
final follow = GraphNodeFollowPointerInteraction<int, int>(
  nodeId: 'a',
  markId: 'network',
  pinOnEnd: true,
);
// 将 follow 加入 ChartOption.interactions
```

鼠标悬停或主按钮、触摸按下后立即跟随，按下后可继续移出图表，其他指针不会接管当前跟随
坐标转换包含视口缩放和平移，复用布局的节点拖拽接口，力布局中其他节点继续运动
鼠标离开或抬起时默认恢复原有固定状态，`pinOnEnd: true` 会在正常结束后固定在最后位置
取消、禁用后的下一次指针事件、布局重建和交互销毁会释放临时跟随，不新增固定状态
目标节点不存在或尚无布局位置时忽略输入，多个候选图重叠时优先选择绘制层级更高的图，层级相同时优先后注册的图

`GraphHitTester` 为图交互提供统一命中入口，支持按 `markId` 筛选，`hitTest` 返回首个命中，`hitTestAll` 返回全部命中
绘制层级更高的视图优先，层级相同时后传入的视图优先，同一视图内节点优先，节点或边内部沿用视图的命中顺序
结果通过 `GraphNodeHitResult` 和 `GraphEdgeHitResult` 区分节点与边，并携带 `view`、`runtime`、`element`、`globalPosition` 和 `localPosition`
`localPosition` 为包含视口缩放和平移的内容坐标，保存结果后可通过 `isCurrent` 判断是否仍然有效

`GraphSelectionModel` 绑定单个 Graph，可供多个交互共享，并通过 `addListener` / `removeListener` 订阅选择变化
`selectedNodes` 和 `selectedEdges` 返回只读快照，布局重建不会清空选择

```dart
final selection = GraphSelectionModel<int, int>(graph);
const hitTester = GraphHitTester<int, int>(markId: 'network');

// 在交互回调中传入图表事件的全局坐标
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

选择操作按节点或边的 ID 去重，输入会解析为当前图的数据，不存在的 ID 会抛出 `ArgumentError` 且保留原选择
每次有效操作只发送一次通知，集合没有变化时不通知；方法返回值表示选择是否发生变化
`selectHit` 默认替换选择，`additive: true` 表示追加，会忽略其他 Graph 或已过期的命中
修改 Graph 数据后调用 `selection.synchronize()`，移除已删除的选择并更新同 ID 的数据引用
替换为另一个 Graph 时创建对应的选择模型，不再使用时调用 `selection.dispose()`

四种图交互都使用公共命中器和 `markId` 筛选，传入选择模型时还会限定为该模型绑定的 Graph
邻居和路径交互通过选择模型输出结果，可供外部 UI 或聚焦交互订阅

```dart
final neighborsSelection = GraphSelectionModel<int, int>(graph);
final pathSelection = GraphSelectionModel<int, int>(graph);
final pins = GraphNodePinInteraction<int, int>(
  markId: 'network',
  enableDrag: true,
  pinOnDragEnd: true,
  toggleOnTap: false,
);
final neighbors = GraphNeighborsHighlightInteraction<int, int>(
  selection: neighborsSelection,
  markId: 'network',
  direction: GraphTraversalDirection.both,
  hops: 2,
);
final paths = GraphPathHighlightInteraction<int, int>(
  selection: pathSelection,
  markId: 'network',
  algorithm: GraphPathAlgorithm.dijkstra,
  direction: GraphTraversalDirection.outgoing,
  useEdgeWeights: true,
);
final focus = GraphFocusInteraction<int, int>(
  selection: pathSelection,
  markId: 'network',
  events: const [TriggerEvent.doubleTap],
  padding: 24,
);
```

将 `[pins, neighbors, paths, focus]` 传入 `ChartOption.interactions` 即可组合使用
双击事件需要设置 `gestureConfig: const GestureConfig(enableDoubleTap: true)`
需要立即响应单击时可同时设置 `ignoreTapOnDoubleTap: false`
邻居与路径使用各自的选择模型时可独立维护结果，共用模型时两者会更新同一份选择

`GraphNeighborsHighlightInteraction` 默认悬停高亮，移开节点清理；配置 `events: const [TriggerEvent.tap]` 后使用点击，点击同一节点或背景清理
`direction` 支持 `outgoing`、`incoming`、`both`，`hops` 表示最大跳数，零跳仅高亮自身
无向边在任一方向下都可双向遍历，多跳结果包含扩展各层节点时遍历到的边
可以调用 `highlightNode(node)` 和 `clear()` 控制高亮

`GraphNodePinInteraction` 的拖拽和固定行为由以下字段决定

| 字段 | 默认值 | 行为 |
| --- | --- | --- |
| `enableDrag` | `true` | 是否允许拖拽节点 |
| `pinOnDragEnd` | `false` | 成功拖动并释放后是否保持固定，取消拖动不会新增固定 |
| `toggleOnTap` | `true` | 点击节点时切换固定状态 |

支持调用 `pinNode(node)`、`unpinNode(node)`、`togglePin(node)`、`isPinned(node)` 和 `releaseAll()`
同一数据在多个视图中展示时可传入 `view` 指定目标，`releaseAll()` 释放当前作用范围内的所有固定节点
固定位置可跨布局重建继承，支持普通坐标布局、`GraphForceLayout`、`GraphForceDirectedLayout` 和 `ForceAtlas2Layout`
动态布局在显式固定或解除固定后重新运行，力导向布局的 `fixedPosFun` 预设也可由交互解除
`GraphNodeDragInteraction` 保留兼容入口，复用同一实现并默认关闭点击固定
交互销毁会取消正在进行的临时拖拽，已经确认的固定位置保留到显式解除

`GraphFocusInteraction` 默认点击节点聚焦，点击已选节点时适配所选子图，双击背景适配全图
可以调用 `focusNode(node)`、`focusSelection()` 和 `fitAll()`，也可开启 `focusOnSelectionChange` 自动跟随选择变化
聚焦计算包含节点、边和标签的当前边界，保留 `padding` 指定的屏幕边距，并遵循相机的最小和最大缩放限制
全图适配不会修改布局或选择，空选择或尚未准备好几何时不调整视口

`GraphPathHighlightInteraction` 第一次点击设置起点，第二次点击设置终点，第三次点击重新选择起点，点击背景清理
默认按边数求最短路径，`useEdgeWeights: true` 使用 `Edge.weight`，`edgeWeight` 回调可自定义代价且优先于该字段
`algorithm` 直接选择 `dart_graph` 的路径算法，默认是 `GraphPathAlgorithm.dijkstra`

| `GraphPathAlgorithm` | 对接的库接口 | 权重与计算范围 |
| --- | --- | --- |
| `dijkstra` | `shortestPathTo` | 非负权，查询起点到终点 |
| `aStar` | `aStar` | 非负权，支持 `heuristic` 启发函数 |
| `bellmanFord` | `shortestPathByBellmanFord` | 支持负权，检测起点可达的负权环 |
| `johnson` | `shortestPathsByJohnson` | 支持负权，检测全图负权环，每次查询会计算所有顶点对的路径 |

权重必须是有限数，Dijkstra 和 A* 要求非负权，Bellman-Ford 与 Johnson 遇到负权环时会抛出 `StateError`
方向仍遵循 `GraphTraversalDirection` 和每条边的有向属性，负权边被配置为双向遍历时会形成负权环
A* 的 `heuristic(current, goal)` 接收原图节点，仅在选择 `aStar` 时调用，省略时使用零估计
启发值必须有限，与实际代价使用同一尺度，终点估值为零且不高估剩余代价时才能保证最短路径
查询使用独立的图与边权副本，返回的节点和边仍为原图对象，库算法的重赋权不会改变原图
`findPath(start, end)` 仅查询，`showPath(start, end)` 同时更新选择与高亮，结果提供有序 `nodes`、`edges` 和总 `cost`
不可达时路径为 `null`，保留两个端点的高亮，`clear()` 清理端点和选择

高亮默认使用 Graviz 的 `NodeState.active` 和 `NodeState.inactive`，支持通过 `activeState`、`inactiveState` 配合自定义 `stateResolver` 调整样式
布局重建后会重新应用高亮，交互销毁只撤销自身添加的状态，多个图高亮交互共用状态时不会互相清理
不再使用时分别销毁交互和由调用方创建的选择模型

## Additional information

TODO: Tell users more about the package: where to find more information, how to
contribute to the package, how to file issues, what response they can expect
from the package authors, and more.
