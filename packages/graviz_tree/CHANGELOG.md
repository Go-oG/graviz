## Unreleased

* Tree links now default to curves or polylines based on growth direction and node size. Indented trees support `cornerRadius`. Set it to 0 for square corners. Explicit `lineStyle` settings still take precedence.

### Fixes and performance

* Flat trees now handle numeric and string IDs consistently. Copying a chart preserves link and leaf settings. HTTP failures propagate to callers.
* Prevented sorting from mutating shared trees and isolated Resquare row caches. Fixed degenerate circles in Pack, drill-down races, stale edges and image cache disposal.
* Tree layouts now share an iterative Buchheim implementation and branch grouping logic for deep trees, collapsed branches and depth limits. Pack now supports drill-down.
* Added `VisibleTreeDataProvider` to create marks for expanded branches, a hover highlight overlay and tree-specific node and link presets.
* Large static trees now build a spatial index in preorder groups and reuse the main index during zoom. Charts skip animation diffs when animation is disabled and neither labels nor layout postprocessing are needed. See the [benchmarks](benchmark/RESULTS.md).

### Migration

* New code can use `TidyTreeLayout`, `ClusterLayout` and `SunburstLayout`. Existing layout classes and `TreeD3Layout.skipTidy` remain available.
* Prefer `sizeFun`, `levelGap` and `nodeGap` in `TidyLayout`. The earlier parameters `nodeSizeFun`, `parentChildMargin` and `peerMargin` still work.
* Removed `rootInCenter`, `optShowNode`, `usePolar` and `TidyLayoutType.basic`. For layered layouts, use `TidyLayoutType.layeredTidy`.
* The package entry point no longer exports the Tidy implementation, enclosing circle helpers, `TreeInnerNode`, `SunburstData`, `DynamicHierarchicalLayout` or unused layout conversion functions.
* `JsonTreeDataProvider.buildTree()` can now return asynchronously. Use `await` when calling it directly or `treeFromJson` for synchronous parsing.
* With the default relationship highlighting on large charts, set `overlayThreshold: null` to restore per-mark highlight updates.

## 0.0.2

* Added a `TidyTreeLayout` example with variable node sizes and a left-to-right layout.

## 0.0.1

* Added tree, treemap, sunburst, partition and circle packing layouts.
