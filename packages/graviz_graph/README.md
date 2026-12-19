# graviz_graph

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_graph.dart)

Use `GraphMark<V, E>` to draw a network in a Graviz chart. `V` is the vertex payload type and `E` is the edge payload type. The layout provides geometry for nodes and links. Interactions handle dragging, selection, path highlighting and camera focus.

<p align="center">
  <a href="../../examples/lib/src/examples/relationships/network/dagre.dart"><img src="../../examples/assets/previews/relationships/network/dagre.png" width="31%" alt="Layered graph" title="Layered graph · View source"></a>
  <a href="../../examples/lib/src/examples/relationships/network/combo_combined.dart"><img src="../../examples/assets/previews/relationships/network/combo_combined.png" width="31%" alt="Nested groups" title="Nested groups · View source"></a>
  <a href="../../examples/lib/src/examples/relationships/flow/sankey.dart"><img src="../../examples/assets/previews/relationships/flow/sankey.png" width="31%" alt="Sankey diagram" title="Sankey diagram · View source"></a>
</p>

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_graph: ^0.0.1
```

## Choose a layout

| Layout | Use case | Example |
| --- | --- | --- |
| `GSnakeLayout` · `GraphGridLayout` | Ordered steps and grids | [Snake layout](../../examples/lib/src/examples/relationships/network/snake.dart) |
| `GCircularLayout` · `GConcentricLayout` · `GRadialLayout` | Arrange nodes by ring or distance | [Radial layout](../../examples/lib/src/examples/relationships/network/radial.dart) |
| `GDagreTransform` | Layered dependencies | [Dagre](../../examples/lib/src/examples/relationships/network/dagre.dart) |
| `GraphForceLayout` · `FruchtermanLayout` · `ForceAtlas2Layout` | Explore clusters and connectivity | [ForceAtlas2](../../examples/lib/src/examples/relationships/network/force/force_atlas2.dart) |
| `ComboCombinedLayout` | Choose algorithms within and between groups | [Nested groups](../../examples/lib/src/examples/relationships/network/combo_combined.dart) |
| `SankeyLayout` · `ChordLayout` | Compare flows and transfers | [Sankey](../../examples/lib/src/examples/relationships/flow/sankey.dart) |

Give vertices and edges stable IDs in a `Graph`. Reference vertex IDs with `fromVid` and `toVid`. For JSON, `jsonGraphData` reads `nodes` and `links` by default, with `source` and `target` for the endpoints and `value` for edge weight. Other inputs include `csvGraphData` and `GraphHttpDataProvider`.

The [Sankey layout](../../examples/lib/src/examples/relationships/flow/sankey.dart) reads `Edge.weight` by default. Override `edgeWeightFun` to supply a different flow measure. See the [chord example](../../examples/lib/src/examples/relationships/flow/chord_diagram.dart) for transfers between categories.

## Start with a snake layout

Place `Chart(snakeOption())` in a bounded parent. Keep the resulting option in `State` across rebuilds. To try the interactive controls, install dependencies at the repository root first, then run the following from this package directory.

```sh
cd ../../examples
flutter run -t lib/src/examples/relationships/network/snake.dart
```

`GSnakeLayout` arranges visible nodes in order, starting from the left with five nodes per row by default. The example connects 0 through 15. Nodes 5, 10 and 15 sit directly below 4, 9 and 14. The graph supplies the edges.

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

With `SnakeFitMode.auto`, axes without explicit spacing fill the available space. For example, `rowSpacing: 40` fixes the vertical gap at 40 logical pixels while column spacing adapts. Set `firstRowDirection: TextDirection.rtl` to start on the right.

| Option | Behavior |
| --- | --- |
| `nodesPerRow` | Upper limit per row. Pass `null` to wrap based on width, node dimensions and spacing |
| `rowSpacing`, `columnSpacing` | Gaps between cell edges. The default on an unstretched axis is 24 |
| `fitMode` | `stretch` fills both axes. `fitWidth` and `fitHeight` fill one. `none` preserves gaps. `contain` scales center distances uniformly. Symbol sizes stay fixed |
| `verticalDirection` | Use `VerticalDirection.up` to start at the bottom |
| `lastRowAlignment` | `SnakeLastRowAlign.start` continues from the turn. Alternatives are `center`, `end` and `spaceBetween` |
| `padding`, `alignment` | Inset the grid with `EdgeInsets` and position it with `Alignment`. Defaults to centered |
| `nodeSizeFun`, `nodeSpaceFun` | Uniform cell sizes use the largest width and height including clearance |
| `preventOverlap` | Permit overflow when necessary to keep cells apart |
| `sort` | Return ascending sort weights for visible nodes. Edge endpoints stay the same |

## Nested groups and combined layouts

`ComboCombinedLayout` arranges groups from the inside out, following [AntV Layout v5](https://github.com/antvis/layout/tree/v5/src/algorithm/combo-combined). Return a group ID from `groupId` to place matching vertices together. Return `null` to keep a vertex at the top level.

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

`outerLayout` arranges top-level groups and ungrouped nodes. The `layout` callback receives a non-null group ID and arranges its direct members.

- The layout caches child algorithms by ID and reuses them while the group exists. It releases unused instances when a group disappears, an algorithm is replaced or the layout is disposed. Shared instances are released once.
- Call `layout.replaceLayout('sales', FruchtermanLayout<Map<String, Object>, int>(seed: 7))`, then `option.requestLayout(markId)` to change one group. A null ID selects the outer level. A null replacement restores the default. Returning groups consult the callback again. See the [interactive example](../../examples/lib/src/examples/relationships/network/combo_combined.dart).
- With the same members and projected edges, a group reuses its subgraph, runtime, view and elements. Unchanged weights, sizes, spacing and bounds also allow reuse of positions, skipping another layout pass. Moving a group translates its children. Changing only its padding affects the bounding box used by its parent.
- Replacing or reordering vertices and changing projected edge endpoints, order, direction, weights or data references rebuilds affected groups. Canceled or failed layouts discard their runtime. For external state or in-place payload edits, call `layout.invalidateLayoutResult(groupId)` before requesting layout. Use `null` for the outer level.

Implicit groups do not add graph vertices. To render group boxes or nest groups, add vertices with `isCombo: true` and point children at them with `parentId`. Custom payloads can use callbacks. When `groupId` is set, explicit groups with matching IDs take precedence and `parentId` still controls nesting between groups.

Here one group uses a grid and the other uses a dynamic force layout. Cross-group edges participate in the outer layout and still connect their original endpoints.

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

- The default outer algorithm is `GraphForceLayout` with rectangular collision detection. Groups default to `GConcentricLayout` when `layout` is absent or returns `null`.
- Child layouts expose centers through `nodeDragPosition`. Each frame submitted by a dynamic child or outer layout updates nodes, boxes and links together. A frame can cover multiple iterations. Set that layout’s `maxFrameBudget` to `Duration.zero` to inspect individual iterations.
- Node sizes come from `nodeSizeFun` or size encodings and default to 20 × 20. Group bounds include `comboPadding` on each side, 10 by default. Empty groups have zero size. Visible nodes with missing or filtered parents move to the outer level.
- For layout clearance, node dimensions increase by `nodeSpacing` and group dimensions by `comboSpacing / 2`. Override individual values with `nodeSpaceFun`, `comboSpaceFun` and `comboPaddingFun`.

## Fruchterman force layout

`FruchtermanLayout` follows [AntV Layout v5](https://github.com/antvis/layout/tree/v5/src/algorithm/fruchterman) for repulsion, attraction along edges and gravity toward the canvas center. With `clustering` enabled, nodes also move toward their cluster centroid.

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

- The layout uses the view’s size and center by default. Override `width`, `height` or `center`, supply initial coordinates with `initialPosFun` or fix nodes with `fixedPosFun`.
- Map payloads can provide `x`, `y`, `fx`, `fy` and `cluster`. With `dimensions: 3`, `z` and `fz` are also read. The canvas shows x and y. Read depth from `FruchtermanLayoutAttr.z`.
- Defaults are `gravity: 10`, `clusterGravity: 10`, `speed: 5` and up to 1,000 iterations. Pairwise repulsion makes each iteration O(V² + E). Set `maxIterations` or combine `minMovement` and `distanceThresholdMode` for early stopping by maximum, minimum or mean movement.

## Drag and pin nodes

Add `GNodePinInteraction` to the chart. Use `markId` to target a specific `GraphMark`.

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

Dragging preserves the pointer offset from the node center across zoom and pan, even if the pointer leaves the view. Nodes, labels and straight edges move together. Built-in rectangular layouts such as grid, circular and snake use `EdgeLineAttr` for straight edges. Custom layouts can define edge geometry with `toShape` and refresh it through `updateShapePosition` or a rebuild. Set `drawEdge: false` on the mark to show nodes alone.

`GraphForceLayout` reactivates the simulation and fixes the dragged node while others move. On release or cancellation it restores the original `fx` and `fy` unless a pin is retained. Ordinary `OffsetLayoutAttr` layouts and `ForceAtlas2Layout` pause and keep the manually adjusted position.

Custom layouts can override `GraphLayout.nodeDragPosition`, `startNodeDrag`, `dragNode` and `endNodeDrag`. Return a center in view content coordinates, or `null` to exclude a node. Dispose of retired interactions to release temporary drag state and restore the cursor.

Add `follow` to `ChartOption.interactions` to follow the pointer from anywhere in the chart, including empty space and transparent nodes.

```dart
final follow = GNodeFollowPointerInteraction<int, int>(
  nodeId: 'a',
  markId: 'network',
  pinOnEnd: true,
);
```

Hover, primary press or touch starts tracking. A pressed pointer keeps control outside the chart. The layout handles zoom and pan while other force nodes continue to move. A normal release or exit restores the original pin unless `pinOnEnd` is enabled. Cancellation, disabling, rebuilding or disposal releases temporary tracking. Missing or unpositioned targets are ignored. Overlapping views are resolved by paint order and then reverse registration order.

## Hit testing and selection

The following snippets reuse `graph` and the imports above. Pass the chart event’s global position to `handleGraphPoint`.

`GraphHitTester` accepts a `markId` filter. `hitTest` returns the first hit and `hitTestAll` returns all hits. Higher views win, followed by later views at the same level. Nodes precede edges within each view. `GraphNodeHitResult` and `GraphEdgeHitResult` carry the view, runtime, element and both positions. `localPosition` accounts for camera transforms. Check `isCurrent` before reusing a saved hit.

`GSelectionModel` binds to one graph. Multiple interactions can share it and subscribe with `addListener` and `removeListener`. The read-only snapshots `selectedNodes` and `selectedEdges` survive layout changes.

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

Selection operations deduplicate IDs and resolve current graph objects. Unknown IDs throw `ArgumentError` without changing the selection. Changes notify once and the return value reports whether anything changed. `selectHit` replaces by default, appends with `additive: true` and ignores stale hits or hits from another graph. After edits call `selection.synchronize()` to refresh references and remove deleted IDs. Create a new model for a different graph and dispose of the old one.

## Combine neighbor, path and focus interactions

These interactions use the common hit tester and the `markId` filter. Passing a selection also limits them to the bound graph. The selection can drive external UI or camera focus.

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

Pass `[pins, neighbors, paths, focus]` to `ChartOption.interactions`. Enable double taps with `gestureConfig: const GestureConfig(enableDoubleTap: true)`. Set `ignoreTapOnDoubleTap: false` for immediate single taps. Separate selection models keep neighbor and path results independent. Sharing a model makes both write to the same selection.

`GNeighborsHighlightInteraction` highlights on hover and clears on exit. With `events: const [TriggerEvent.tap]`, tap the same node or background to clear. Choose `outgoing`, `incoming` or `both` and set the maximum `hops`. Zero highlights the starting node alone. Undirected edges work both ways. Multi-hop results include traversed edges. Use `highlightNode(node)` and `clear()` for programmatic control.

### Pinning

| Option | Default | Effect |
| --- | --- | --- |
| `enableDrag` | `true` | Allows dragging |
| `pinOnDragEnd` | `false` | Pins after a successful drag. Cancellation adds no pin |
| `toggleOnTap` | `true` | Toggles a pin on tap |

Use `pinNode(node)`, `unpinNode(node)`, `togglePin(node)`, `isPinned(node)` and `releaseAll()`. Supply `view` for data displayed in several views. Pins survive layout rebuilds in coordinate layouts, `GraphForceLayout`, `GraphForceDirectedLayout`, `FruchtermanLayout` and `ForceAtlas2Layout`. Dynamic layouts restart after pin changes, including overrides of `fixedPosFun`. `GNodeDragInteraction` disables tap-to-pin by default. Disposal cancels a drag while confirmed pins persist until released.

### Camera focus

`GFocusInteraction` defaults to tapping a node to focus it, tapping a selected node to fit the selection and double-tapping the background to fit the graph. Use `focusNode(node)`, `focusSelection()`, `fitAll()` or `focusOnSelectionChange`. Fitting includes node, edge and label bounds and respects screen padding and zoom limits. It leaves layout and selection intact. Empty selections or missing geometry leave the camera unchanged.

### Path queries

`GPathHighlightInteraction` takes a start and end on consecutive taps. A third tap starts over and a background tap clears. It counts edges by default. Enable `useEdgeWeights` for `Edge.weight` or supply `edgeWeight` to override it. The default algorithm is `GraphPathAlg.dijkstra`.

| `GraphPathAlg` | `dart_graph` method | Weights and scope |
| --- | --- | --- |
| `dijkstra` | `shortestPathTo` | Nonnegative weights, single pair |
| `aStar` | `aStar` | Nonnegative weights with an optional `heuristic` |
| `bellmanFord` | `shortestPathByBellmanFord` | Negative weights allowed, detects negative cycles reachable from the start |
| `johnson` | `shortestPathsByJohnson` | Negative weights allowed, detects cycles of negative cost anywhere and computes all pairs per query |

Weights must be finite. Bellman–Ford and Johnson throw `StateError` on a relevant negative cycle. Traversal follows `GTraversalDir` and edge direction. Traversing a negative edge in both directions creates a negative cycle. The A* heuristic receives original vertices and defaults to zero. Use a finite estimate on the cost scale that never overestimates and is zero at the goal.

Queries use a separate graph so reweighting leaves the original intact. `findPath(start, end)` queries only. `showPath(start, end)` also updates selection and highlighting. Results contain ordered original `nodes`, `edges` and total `cost`. Unreachable paths return `null` and showing one keeps both endpoints highlighted. `clear()` removes the endpoints and selection.

Highlighting defaults to `NodeState.active` and `NodeState.inactive`. Customize `activeState` and `inactiveState` with a `stateResolver`. Each interaction reapplies its own states after layout and releases only its own contributions on disposal. Dispose of interactions and caller-owned models when finished.

## License

[BSD-3-Clause](LICENSE)
