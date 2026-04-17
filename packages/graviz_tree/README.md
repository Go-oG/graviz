# Graviz Tree

为 Graviz 提供 Tree、TreeMap、Sunburst、Partition、Flame 和 Circle Packing 层级可视化。

## 统一交互基础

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

## Tree 示例

下面的示例使用单击选择、长按折叠、双击聚焦，悬停时高亮祖先链。

```dart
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
  coord: [CustomCoord()],
  marks: [
    TreeMark<String>(
      id: 'tree',
      dataProvider: ConstTreeDataProvider(tree, idGetter: nodeId),
      transformLayout: TidyLayout<String>(),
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
高亮使用 `active / inactive`，持久选择使用 `selected / unselected`。
层级交互会分别记录自己添加的状态，清理高亮不会清除其他层级交互持有的状态。

`TreeSelectInteraction` 支持 `multiSelect`、`toggleOnHit` 和 `clearOnMiss`。
默认可以用 Ctrl 或 Command 追加选择，设置 `additiveOnModifier: false` 可关闭此行为。

折叠目前适配 `TreeD3Layout`（含 `skipTidy` 模式）和 `TidyLayout`。
其他布局通过 `supportExpandCollapse` 声明能力，展开折叠交互会忽略尚未适配的布局。
折叠只影响可见拓扑，不删除或改写原始树的父子关系。
控制器提供 `expand`、`collapse`、`toggle`、`reveal`、`expandAll`、`collapseAll` 和 `reset`。
也可以通过 `TreeExpandCollapseInteraction.toggleNode(node)` 连接业务中的展开按钮。

## TreeMap 下钻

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
```

将 `treemap` 放入 `ChartOption.marks`，将 `drill` 放入 `ChartOption.interactions`。
矩形 TreeMap、Sunburst、Partition 和 Flame 支持下钻，其他布局由 `canDrillDown` 判断。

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
