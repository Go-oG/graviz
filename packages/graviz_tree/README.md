# graviz_tree

**简体中文** · [English](README_en.md) · [Graviz](../../README.md) · [公开 API](lib/graviz_tree.dart)

将 `Tree<D>` 映射成节点连线图或按面积划分的层级图。数据源负责读取树，布局决定节点的位置与大小，选择、展开和下钻由各自的控制器管理。

<p align="center">
  <a href="../../examples/lib/src/examples/relationships/tree/tidy_tree.dart"><img src="../../examples/assets/previews/relationships/tree/tidy_tree.png" width="31%" alt="树形布局" title="树形布局 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/relationships/tree/mind_map.dart"><img src="../../examples/assets/previews/relationships/tree/mind_map.png" width="31%" alt="思维导图" title="思维导图 · 查看源码"></a>
  <a href="../../examples/lib/src/examples/relationships/tree/radial_tree.dart"><img src="../../examples/assets/previews/relationships/tree/radial_tree.png" width="31%" alt="径向树图" title="径向树图 · 查看源码"></a>
</p>

## 安装

将下列依赖合并到应用的 `pubspec.yaml`，再运行 `flutter pub get`。SDK 要求和本地开发步骤见[工作区说明](../../README.md#依赖配置)。

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_tree: ^0.0.1
```

## 选择图形

| 标记 | 布局 | 示例与实现 |
| --- | --- | --- |
| `TreeMark` | `TidyTreeLayout` · `ClusterLayout` | [看清父子关系和分支](../../examples/lib/src/examples/relationships/tree/tree_layouts.dart) |
| `TreeMapMark` | `RectTreeMapLayout` | [比较矩形面积并逐级下钻](../../examples/lib/src/examples/relationships/treemap/treemap_drill_down.dart) |
| `TreeMapMark` | `SunburstLayout` | [按同心圆环显示层级](../../examples/lib/src/examples/relationships/sunburst/sunburst.dart) |
| `TreeMapMark` | `FlameLayout` | [火焰图与冰柱图的布局实现](lib/src/layout/treemap/flame_layout.dart) |
| `TreeMapMark` | `PackLayout` | [用嵌套圆表示分组](../../examples/lib/src/examples/relationships/packing/circle_packing.dart) |

## 构建可交互的树图

将 `Chart(option)` 放在有界容器中。单击选择分支，长按展开或折叠，双击聚焦，悬停时高亮祖先链。长按和双击需要在 `gestureConfig` 中启用。后面的示例复用这里的导入、树和控制器。

```dart
import 'dart:ui' show Size;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

final tree = Tree<String>()
  ..add(null, '公司')
  ..add('公司', '研发')
  ..add('研发', '客户端')
  ..add('研发', '服务端')
  ..add('公司', '设计');

String nodeId(TreeNode<String> node) => node.data;

final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
final expansion = TreeExpansionController<String>(
  nodeIdGetter: nodeId,
  initialDepth: 1,
);
final focus = TreeFocusInteraction<String>(markId: 'tree');

final option = ChartOption(
  gestureConfig: const GestureConfig(enableLongPress: true, enableDoubleTap: true),
  marks: [
    TreeMark<String>(
      id: 'tree',
      dataProvider: ConstTreeDataProvider(tree, idGetter: nodeId),
      layout: TidyTreeLayout<String>(),
      expansionController: expansion,
    ),
  ],
  interactions: [
    TreeRelationHighlightInteraction<String>(
      markId: 'tree',
      scope: TreeRelationScope.ancestors,
    ),
    TreeSelectInteraction<String>(
      markId: 'tree',
      selection: selection,
      scope: TreeSelectionScope.subtree,
    ),
    TreeExpandCollapseInteraction<String>(
      markId: 'tree',
      events: const [TriggerEvent.longPress],
    ),
    focus,
  ],
);
```

`TreeRelationScope` 还支持 `descendants` 和 `siblings`。
持久选择使用 `selected / unselected`。关系高亮默认使用 `active / inactive`。
开启 `dimOthers` 且使用默认状态和样式解析器时，超过 256 个图元的视图改用叠加层，仅重绘高亮部分。
业务代码若需要读取每个图元的持久高亮状态，可设置 `overlayThreshold: null`。
指针经过节点间隙时默认等待 36 毫秒再清除高亮，设置 `hoverGapDelay: Duration.zero` 可立即清除。
层级交互会分别记录自己添加的状态，清理高亮不会清除其他层级交互持有的状态。

`TreeSelectInteraction` 支持 `multiSelect`、`toggleOnHit` 和 `clearOnMiss`。
默认可以用 Ctrl 或 Command 追加选择，设置 `additiveOnModifier: false` 可关闭此行为。

所有内置节点连线布局都支持折叠，自定义布局通过 `supportExpandCollapse` 声明能力。
折叠只影响可见拓扑，不删除或改写原始树的父子关系。
控制器提供 `expand`、`collapse`、`toggle`、`reveal`、`expandAll`、`collapseAll` 和 `reset`。
也可以通过 `TreeExpandCollapseInteraction.toggleNode(node)` 连接业务中的展开按钮。

## 命中检测与选择

所有层级交互从 `package:graviz_tree/graviz_tree.dart` 导入，使用图表事件坐标，并支持 `markId` 定位目标图。

`TreeHitTester<D>` 返回带有视图、运行时、节点、元素、全局坐标与局部坐标的命中快照。
`TreeNodeHitResult.isCurrent` 会在布局重建、下钻、折叠、节点移除或视图销毁后失效。
节点优先于连线，高层视图优先于低层视图，坐标换算包含相机平移与缩放。

| `TreeHitStrategy` | 行为 |
| --- | --- |
| `topmost` | 按绘制层级命中最上方节点 |
| `deepest` | 优先命中层级最深的节点，默认策略 |
| `directChild` | 将命中目标提升到当前显示根的直接子分组 |

`onlyDrawLeaf` 和 `maxVisibleDepth` 同时作用于绘制及交互筛选。
隐藏的父区域不会直接命中，`directChild` 可以从可见叶节点解析出其所属分组。
设置 `includeEdges: true` 可取得 `TreeEdgeHitResult`。

`TreeSelectionModel<D>` 使用 `nodeIdGetter` 保存稳定标识。标识必须在单棵树内唯一，并与数据提供器保持一致。
`selectedRoots` 是用户选择的分支入口，`selectedNodes` 和 `selectedIds` 是根据范围展开后的有效选择。
这些集合都是只读快照。

| `TreeSelectionScope` | 有效选择 |
| --- | --- |
| `node` | 当前节点 |
| `subtree` | 当前节点及其所有后代 |
| `leaves` | 当前分支下的数据叶节点 |

模型支持 `replace`、`add`、`remove`、`toggle`、`clear`、`synchronize` 和 `bindTree`。
修改原树后可调用 `synchronize()`，替换整棵树时可调用 `bindTree(newTree)`。
已绑定交互会在目标视图布局完成后同步数据引用、移除已删除的选择并重新应用图元状态。

## 布局、节点和连线

`TidyTreeLayout` 通过 `mode` 选择布局。默认的 `layered` 按节点大小分层，支持 `levelAlign`。
`uniform` 按点间距排列，`nonLayered` 允许高度不同的相邻分支跨层紧凑排列。
三种模式都接受 `nodeSize`、`sizeFun`、`nodeGap` 和 `levelGap`。前两种支持 `splitFun`。
`uniform` 默认按 `contain` 等比缩放节点中心坐标，`stretch` 分别缩放两个方向，节点尺寸保持不变。
如需按 `nodeGap` 和 `levelGap` 固定步长排列，使用 `fitMode: TreeFitMode.none`。
`ClusterLayout` 默认将叶节点对齐到最外层，设置 `alignLeaves: false` 可以按深度排列。

节点连线布局根据最终节点位置、尺寸和生长方向选择默认连线。

| 布局 | 默认连线 |
| --- | --- |
| `TreeIndentedLayout` | 从父节点向下，再折向左侧或右侧的子节点。默认圆角半径为 4，使用 `cornerRadius: 0` 可切换到直角。 |
| `ClusterLayout`、`TidyTreeLayout.uniform` | 节点中心之间的三次贝塞尔曲线，两端切线沿层级方向。共线时直接绘制直线。 |
| `TidyTreeLayout.layered` | 从节点侧边引出圆角折线，兄弟节点在最近的子节点边界前共用分叉位置。 |
| `TidyTreeLayout.nonLayered` | 在父子节点相向的侧边之间绘制三次贝塞尔曲线。 |
| `TreeMindMapLayout` | 沿水平方向向左右两侧展开，曲线连接节点侧边。 |
| `TreeRadialLayout` | 从圆心向第一层放射，后续曲线的两端沿各自半径方向延伸。 |
| `TreeFishboneLayout` | 主干水平延伸，斜接上下两侧的一级分支，分支内沿竖向折线展开。 |

缩进树可直接设置 `TreeIndentedLayout<String>(cornerRadius: 8)`。圆角会随相邻线段缩短而收小。
指定布局的 `lineStyle` 后，转角、曲率等参数由该样式控制。`TreeMark.lineStyle` 可以再覆盖布局设置。
例如，使用 `const TreeLinkStyle(TreeLink.cubic, curvature: 0.35)` 调整曲率，
使用 `const NormalLineStyle()` 恢复中心到中心的直线。

下面用卡片与圆角肘线展示同一棵树。将 `TreeExpandCollapseInteraction<String>.badge(markId: 'cards')`
加入图表交互后，点击折叠卡片上的数字徽章即可展开该分支。

```dart
final cards = TreeMark<String>(
  id: 'cards',
  dataProvider: VisibleTreeDataProvider(tree, expansionController: expansion),
  layout: TidyTreeLayout<String>(nodeSize: const Size(112, 44)),
  defaultShape: TreeNodeShapeSpec<String>(
    TreeNodeKind.card,
    title: nodeId,
    collapseBadge: true,
  ),
  lineStyle: const TreeLinkStyle(
    TreeLink.elbow,
    anchor: EdgeAnchorMode.directionSide,
    cornerRadius: 6,
    endMarker: TreeMarker.arrow,
  ),
);
```

`TreeNodeKind.header` 将标题放在标题栏，副标题放在下方正文区。
节点默认根据所在区域的底色选择黑字或白字，可用 `foreground` 指定统一的文字颜色。

`TreeLinkStyle` 支持直线、三次或二次贝塞尔、肘线、径向曲线、
径向肘线、渐细分支及鱼骨线。`EdgeAnchorMode` 支持中心、方向侧边、圆形或矩形边界裁剪和自定义端口。
虚线用 `TreeMark.dash` 设置。`TreeEdge.pointAt(t)` 和 `tangentAt(t)` 分别返回沿边的位置和单位切向量，`t` 从 0 到 1。
通过 `TreePathHighlightInteraction.pathStyle` 开启连续路径绘制，
用 `pathDecoration` 设置光晕或端点标记，动画回调可调用 `setDashOffset` 更新虚线相位。

## 大树与数据更新

`VisibleTreeDataProvider` 为节点连线图按展开范围创建数据行和图元，保留完整的逻辑树。
在数据提供器上指定 `expansionController` 和可选的 `maxVisibleDepth`，图表会自动沿用这些设置。
`maxVisibleDepth` 从当前显示根算起，根为第 0 层。多个视图共享数据源时，数据行覆盖各视图的可见节点并集。
原地增删节点后请调用 `refreshTree()`。需要随时访问隐藏节点图元的场景可继续使用 `ConstTreeDataProvider`。
直接使用选择模型时，原地修改树后调用 `synchronize()`，或向 `bindTree` 传入新的 `revision`。

平铺 JSON 的数字 ID 与同值字符串 ID 视为相同标识。使用 `jsonTreeData(json, idKey: 'id')`
可解析含 `id` 和 `parentId` 的记录。在支持 Isolate 的平台上，超过 `isolateThreshold` 的内置 Map
解析会在后台解码并建树。自定义 `builder` 仍在调用线程执行，后台只负责解码。
HTTP 请求失败时数据提供器会抛出异常，调用方可以捕获并决定是否重试。

## 矩形树图下钻

```dart
final drillController = TreeDrillController<String>();
final drill = DrillDownInteraction<String>(
  markId: 'treemap',
  events: const [TriggerEvent.doubleTap, TriggerEvent.keyDown],
  leafBehavior: TreeLeafDrillBehavior.parent,
);

final treemap = TreeMapMark<String>(
  id: 'treemap',
  dataProvider: ConstTreeDataProvider(tree, idGetter: nodeId),
  transformLayout: RectTreeMapLayout<String>(
    layout: const SquareLayout(),
    valueFun: (node) => node.isLeaf ? 1 : 0,
  ),
  drillController: drillController,
  onlyDrawLeaf: false,
  maxVisibleDepth: 2,
);

final drillOption = ChartOption(
  marks: [treemap],
  gestureConfig: const GestureConfig(enableDoubleTap: true),
  interactions: [drill],
);
```

使用 `Chart(drillOption)`，双击节点进入下一级。
矩形 TreeMap、Sunburst、Flame 和 Pack 支持下钻，其他布局由 `canDrillDown` 判断。

- `maxVisibleDepth` 从当前显示根开始计算，根节点深度为零
- 到达显示深度上限的分支按显示末端处理，仍保留原始子节点与聚合值
- `TreeLeafDrillBehavior.ignore` 忽略叶节点，`parent` 从叶节点进入其父分组
- `onBeforeDrillDown` 可异步取消下钻，过期或销毁后的请求不会提交
- `onAfterDrillDown` 在下钻状态更新后调用，视图的 `layoutChanges` 在布局与动画完成后通知
- `drillUp(context)` 返回上一条访问记录，`reset(context)` 返回初始显示根
- 配置 `TriggerEvent.keyDown` 后，Escape 或 Backspace 可以返回上一条访问记录

`drillController.breadcrumb` 提供真实祖先路径，`drillStack` 提供访问历史。
通过监听 `drillController` 构建面包屑，点击祖先时调用 `drillController.drillToAncestor(node)`。
数据更新后，下钻控制器会按稳定标识恢复仍存在的路径，已删除的分支退回到有效历史节点。

## 聚焦、路径与框选

`TreeFocusInteraction` 默认在双击时聚焦节点，双击空白时适配当前可见内容。
它也提供 `focusNode(node)`、`focusSubtree(node)`、`focusSelection()` 和 `fitAll()`。
聚焦只改变相机，不改变下钻根、布局或选择。设置 `focusSubtreeOnHit: true` 可聚焦整个分支。
传入 `selection` 并设置 `focusOnSelectionChange: true` 可以跟随选择。

`TreePathHighlightInteraction` 默认用连续两次单击确定起点和终点，高亮经过最近公共祖先的路径。
也可以调用 `showPath(view, start, end)`，通过只读 `path` 获取结果，通过 `clear()` 清理。
原始节点不要求数据值唯一，路径计算使用节点身份。

```dart
final brush = TreeBrushSelectInteraction<String>(
  markId: 'treemap',
  selection: selection,
  brush: const Brush(strategy: BrushHitStrategy.center),
  scope: TreeSelectionScope.node,
  leavesOnly: true,
);
```

框选复用 Graviz 的选区显示、移动、调整和清除流程，默认仅命中当前显示的末端节点。
`mergeBranches` 会合并父子同时命中的分支入口。
`hitStrategy: TreeHitStrategy.directChild` 配合 `scope: TreeSelectionScope.subtree` 可以按分组框选。
框选的 `intersect / contain / center` 沿用 `BrushHitStrategy` 的包围盒语义，圆形与扇形也使用其包围盒。
设置 `brush.emitChangeDuringUpdate: true` 可以在拖动过程中更新选择，默认在结束时提交。

同一手势注册多个交互会同时执行，应根据业务分配触发事件。
路径分析和普通选择都默认使用单击，建议在不同模式下启用。
框选和平移都使用拖动，也应在不同模式下启用。
业务持有的选择模型与控制器应在所属 Widget 销毁时调用 `dispose()`。

## 性能基准

[macOS Release 实测与复现步骤](benchmark/RESULTS.md) 记录了早期 `TreeD3Layout` 在 1 万及 10 万节点时的布局、内存、缩放、悬停和展开折叠。
这些历史数据仅供参考。大型树建议先设置 `initialDepth`，配合 `VisibleTreeDataProvider` 按需创建图元。

## 许可证

[BSD-3-Clause](LICENSE)
