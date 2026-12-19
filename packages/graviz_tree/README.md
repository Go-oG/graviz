# graviz_tree

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_tree.dart)

Visualize a `Tree<D>` with node-link diagrams or space-filling layouts. The provider reads the tree. The layout places and sizes nodes. Separate controllers track selection, expansion and drill-down.

<p align="center">
  <a href="../../examples/lib/src/examples/relationships/tree/tidy_tree.dart"><img src="../../examples/assets/previews/relationships/tree/tidy_tree.png" width="31%" alt="Tidy tree" title="Tidy tree · View source"></a>
  <a href="../../examples/lib/src/examples/relationships/tree/mind_map.dart"><img src="../../examples/assets/previews/relationships/tree/mind_map.png" width="31%" alt="Mind map" title="Mind map · View source"></a>
  <a href="../../examples/lib/src/examples/relationships/tree/radial_tree.dart"><img src="../../examples/assets/previews/relationships/tree/radial_tree.png" width="31%" alt="Radial tree" title="Radial tree · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_tree: ^0.0.1
```

## Choose a representation

| Mark | Layout | Examples and source |
| --- | --- | --- |
| `TreeMark` | `TidyTreeLayout` · `ClusterLayout` | [Trace parent-child relationships](../../examples/lib/src/examples/relationships/tree/tree_layouts.dart) |
| `TreeMapMark` | `RectTreeMapLayout` | [Compare rectangle areas and drill into groups](../../examples/lib/src/examples/relationships/treemap/treemap_drill_down.dart) |
| `TreeMapMark` | `SunburstLayout` | [Show levels in concentric rings](../../examples/lib/src/examples/relationships/sunburst/sunburst.dart) |
| `TreeMapMark` | `FlameLayout` | [Flame and icicle layout implementation](lib/src/layout/treemap/flame_layout.dart) |
| `TreeMapMark` | `PackLayout` | [Show groups as nested circles](../../examples/lib/src/examples/relationships/packing/circle_packing.dart) |

## Build an interactive tree

Place `Chart(option)` in a bounded parent. Tap to select a branch, long-press to expand or collapse it, double-tap to focus and hover to highlight ancestors. Enable long presses and double taps in `gestureConfig`. Later snippets reuse the imports, tree and controllers below.

```dart
import 'dart:ui' show Size;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

final tree = Tree<String>()
  ..add(null, 'Company')
  ..add('Company', 'Engineering')
  ..add('Engineering', 'Client')
  ..add('Engineering', 'Server')
  ..add('Company', 'Design');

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

`TreeRelationScope` also supports `descendants` and `siblings`. Selection uses `selected` and `unselected`. Relation highlighting defaults to `active` and `inactive`. With `dimOthers` and the default states and resolver, views with more than 256 elements use an overlay to repaint just the highlight. Set `overlayThreshold: null` to read per-element highlight states. The default delay before clearing across gaps is 36 ms. Set `hoverGapDelay: Duration.zero` to clear immediately. Each interaction releases only its own states.

`TreeSelectInteraction` accepts `multiSelect`, `toggleOnHit` and `clearOnMiss`. Holding Ctrl or Command adds to the selection by default. Set `additiveOnModifier: false` to disable this.

All built-in node-link layouts can collapse branches. Custom layouts opt in with `supportExpandCollapse`. Collapsing changes visible topology and preserves the original tree. The controller provides `expand`, `collapse`, `toggle`, `reveal`, `expandAll`, `collapseAll` and `reset`. A custom button can call `TreeExpandCollapseInteraction.toggleNode(node)`.

## Hit testing and selection

Import interactions from `package:graviz_tree/graviz_tree.dart`. They take chart event coordinates and can target a `markId`.

`TreeHitTester<D>` returns a snapshot with the view, runtime, node, element and global and local coordinates. Check `TreeNodeHitResult.isCurrent` after relayout, drilling, collapsing, node removal or view disposal. Nodes take priority over edges and higher views over lower views. Conversion accounts for camera pan and zoom.

| `TreeHitStrategy` | Target |
| --- | --- |
| `topmost` | Last painted node |
| `deepest` | Deepest node, the default |
| `directChild` | The branch directly beneath the displayed root containing the hit |

`onlyDrawLeaf` and `maxVisibleDepth` affect both drawing and hit testing. Hidden parents cannot be hit directly, but `directChild` can recover a group from a visible leaf. Enable `includeEdges` for `TreeEdgeHitResult`.

`TreeSelectionModel<D>` uses `nodeIdGetter`. IDs must be unique within the tree and consistent with the provider. `selectedRoots` contains the branches the user picked. `selectedNodes` and `selectedIds` include all nodes covered by the scope. These are read-only snapshots.

| `TreeSelectionScope` | Included nodes |
| --- | --- |
| `node` | The hit node |
| `subtree` | The node and all descendants |
| `leaves` | Data leaves in the branch |

Use `replace`, `add`, `remove`, `toggle` and `clear` to edit a selection. Call `synchronize()` after in-place changes or `bindTree(newTree)` after replacement. Bound interactions refresh references, remove missing selections and restore element states after layout.

## Layouts, nodes and links

`TidyTreeLayout` defaults to `TidyTreeMode.layered`, which groups levels by node size and supports `levelAlign`. `uniform` uses point spacing. `nonLayered` packs adjacent branches with unequal heights across levels. All three accept `nodeSize`, `sizeFun`, `nodeGap` and `levelGap`. The first two accept `splitFun`.

Uniform mode defaults to `contain`, scaling center positions proportionally. `stretch` scales each axis independently. Both preserve node dimensions. For fixed steps set `fitMode: TreeFitMode.none`. `ClusterLayout` aligns leaves at the outer level by default. Use `alignLeaves: false` to place them by depth.

| Layout | Default links |
| --- | --- |
| `TreeIndentedLayout` | Down from the parent and then toward the child. Corner radius defaults to 4. Use `cornerRadius: 0` for square corners |
| `ClusterLayout`, `TidyTreeLayout.uniform` | Cubic curves between centers, tangent to the growth direction, or straight lines when aligned |
| `TidyTreeLayout.layered` | Rounded elbows from node sides. Siblings share a fork before the nearest child boundary |
| `TidyTreeLayout.nonLayered` | Cubic curves between facing sides |
| `TreeMindMapLayout` | Curves between node sides as branches grow left and right |
| `TreeRadialLayout` | Radial lines from the center, then curves with radial tangents at each end |
| `TreeFishboneLayout` | Horizontal spine with angled branches above and below and vertical elbows within branches |

Set `TreeIndentedLayout<String>(cornerRadius: 8)` to round turns. Radii shrink to fit short segments. A layout’s `lineStyle` controls routing and `TreeMark.lineStyle` can override it. Try `const TreeLinkStyle(TreeLink.cubic, curvature: 0.35)` for a curve or `const NormalLineStyle()` for a straight center-to-center line.

To show cards, use the following mark in a separate chart. Add `TreeExpandCollapseInteraction<String>.badge(markId: 'cards')` to expand a branch by tapping the count on a collapsed card.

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

`TreeNodeKind.header` puts the title in a header and the subtitle in the body. Text defaults to black or white based on the local background. Set `foreground` to override both.

`TreeLinkStyle` supports straight, cubic, quadratic, elbow, radial curve, radial elbow, tapered and fishbone links. `EdgeAnchorMode` supports centers, direction-facing sides, boundary clipping and custom ports. Use `TreeMark.dash` for dashes. `TreeEdge.pointAt(t)` and `tangentAt(t)` sample a position and tangent for t from 0 to 1. Set `TreePathHighlightInteraction.pathStyle` for a continuous path, `pathDecoration` for glow and markers, and call `setDashOffset` to animate a dash pattern.

## Large trees and updates

`VisibleTreeDataProvider` builds rows and elements only for expanded parts of node-link diagrams while retaining the logical tree. Supply `expansionController` and optionally `maxVisibleDepth` on the provider. Views inherit them. The displayed root is depth 0. Shared providers include the union of visible nodes across views.

Call `refreshTree()` after adding or removing nodes in place. Use `ConstTreeDataProvider` if you need element access to hidden nodes. For a standalone selection model, call `synchronize()` or pass a new `revision` to `bindTree`.

For flat JSON, `jsonTreeData(json, idKey: 'id')` reads `id` and `parentId`. A number and its string representation identify the same node. Above `isolateThreshold`, supported platforms can decode and build trees in a background isolate with the built-in map parser. With a custom `builder`, only decoding runs in the background. Catch HTTP errors in the caller to decide when to retry.

## Drill into a treemap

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

Render `Chart(drillOption)` and double-tap a node to descend. Rectangular treemaps, sunbursts, flame charts and packing support drilling. For other layouts check `canDrillDown`.

- `maxVisibleDepth` counts from zero at the displayed root. A branch at the limit acts as a visual leaf and retains its children and aggregate.
- `TreeLeafDrillBehavior.ignore` skips leaves. `parent` enters the parent group of a leaf.
- `onBeforeDrillDown` can cancel asynchronously. Stale or disposed requests never commit.
- `onAfterDrillDown` runs after the state changes. The view’s `layoutChanges` fires after layout and animation finish.
- `drillUp(context)` goes back one visit. `reset(context)` restores the initial root. With `TriggerEvent.keyDown`, Escape or Backspace goes back.

`drillController.breadcrumb` contains the actual ancestry. `drillStack` contains visit history. Listen to the controller for breadcrumb updates and call `drillController.drillToAncestor(node)` when a user chooses an ancestor. After data changes, stable IDs restore surviving paths and deleted branches fall back to a valid history entry.

## Focus, paths and brushing

`TreeFocusInteraction` defaults to double-tapping a node to focus and double-tapping empty space to fit visible content. Methods include `focusNode(node)`, `focusSubtree(node)`, `focusSelection()` and `fitAll()`. Focus changes only the camera. Enable `focusSubtreeOnHit` to include the branch or pass `selection` with `focusOnSelectionChange: true` to follow selection.

`TreePathHighlightInteraction` takes two consecutive taps and highlights the path through the lowest common ancestor. Alternatively call `showPath(view, start, end)`, read the immutable `path` and call `clear()` to reset. Path computation uses node identity, so payloads may repeat.

```dart
final brush = TreeBrushSelectInteraction<String>(
  markId: 'treemap',
  selection: selection,
  brush: const Brush(strategy: BrushHitStrategy.center),
  scope: TreeSelectionScope.node,
  leavesOnly: true,
);
```

Brushing reuses the Graviz brush for display, movement, resizing and clearing. It targets visible terminal nodes by default. `mergeBranches` consolidates overlapping parent and child selections. Combine `TreeHitStrategy.directChild` and `TreeSelectionScope.subtree` to select groups. `BrushHitStrategy` uses bounding boxes for `intersect`, `contain` and `center`, including circles and sectors. Use `emitChangeDuringUpdate: true` on the brush to update during a drag. The default commits at the end.

Interactions sharing a gesture can fire together. Assign separate gestures or modes for path selection and ordinary selection, and for brushing and panning. Dispose of caller-owned models and controllers with the widget.

## Benchmarks

The [macOS release report](benchmark/RESULTS.md) records historical layout time, memory, zoom, hover and expansion measurements for 10,000 and 100,000 nodes with an earlier `TreeD3Layout`. For large trees, start with `initialDepth` and `VisibleTreeDataProvider` to materialize visible elements on demand.

## License

[BSD-3-Clause](LICENSE)
