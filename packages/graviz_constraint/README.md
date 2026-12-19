# graviz_constraint

[简体中文](README_zh.md) · **English** · [Graviz](../../README_en.md) · [Public API](lib/graviz_constraint.dart)

Apply constraints to existing marks such as `PointMark` or `RectMark` through `layoutTransform`. The layout creates and solves nodes. Each mark retains its shape, encodings, styling, interactions and rendering lifecycle.

<p align="center">
  <a href="../../examples/lib/src/examples/views/space/constraint_layout.dart"><img src="../../examples/assets/previews/views/space/constraint_layout.png" width="46%" alt="Constraints and keyframes" title="Constraints and keyframes · View source"></a>
  <a href="../../examples/lib/src/examples/views/space/motion_layout.dart"><img src="../../examples/assets/previews/views/space/motion_layout.png" width="46%" alt="MotionLayout transitions" title="MotionLayout transitions · View source"></a>
</p>

| Task | Entry point |
| --- | --- |
| Place ordinary marks | `PointMark(layoutTransform: ConstraintLayout<Item>(...))` |
| Position graph vertices | `GraphMark(layout: GraphConstraintLayout(...))` |
| Solve positions or measure a container independently | `ConstraintLayout.solve`, `ConstraintLayout.measure` |
| Animate constraint sets and keyframes | `MotionLayout`, `MotionController`, `MotionScene` |
| Measure multiple Flutter children | `ConstraintPanel` and `ConstraintChild` |
| Size a single chart from data | `ConstraintBox` |

## Installation

Add the packages used below to `pubspec.yaml` and run `flutter pub get`. See the [workspace guide](../../README_en.md#dependencies) for SDK requirements and local development.

```yaml
dependencies:
  graviz: ^0.0.1
  graviz_constraint: ^0.0.1
```

## Define layout data

`ConstraintLayout<D extends ConstraintData>` accepts instances of `D` and its subtypes. Extend `ConstraintData` and supply the following members.

- `id` uniquely identifies a node.
- `intrinsicSize` defaults to `Size.zero`.
- `isVirtual` defaults to false. Virtual nodes only participate in layout.
- `configure(ConstraintNode node)` sets constraints on a newly created node.

The layout sets `rawNode` to the source object before calling `configure`. Every measurement and layout pass gets fresh nodes and solver variables. Encoders and runtime queries continue to use the original data.

## Place content below a title

The title starts 16 logical pixels from the top and leading edges. The content sits 12 pixels below it and stretches between 16-pixel margins. The measurement and animation snippets reuse `Item` and these imports.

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

Place `chart` in a bounded parent. `PointMark` draws circles by default. Choose `ShapeSpec.rect` or use `RectMark<Item>` to render rectangles.

## Measure children and their parent

`solve(Size, Iterable<D>)` returns a map of nodes with resolved geometry. `measure(Iterable<D>)` also returns the parent size and flags for insufficient space. Both accept source data.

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

Each parent axis defaults to `SizeMode.fixed` and uses the finite upper limit. `SizeMode.wrap` accepts an unbounded axis and respects the supplied `BoxConstraints`. When content exceeds a limit, the solver runs again, recomputing ratio and percentage sizes on the other axis. Check `widthMeasuredTooSmall` and `heightMeasuredTooSmall` for overflow.

Wrap the chart in `ConstraintBox<D>` to size the outer Flutter widget as well. Its data follows the same type constraints.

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

The box wraps both axes by default. The mark’s default fixed parent consumes the final size. Flutter tight constraints still apply. `Align` and `Center` can loosen them. After a data change, rebuild the outer box and update the chart provider or request layout.

For a fixed canvas with a wrapping logical parent, read `ConstraintLayoutRuntime<D>.parentSize`. Look up original elements with `runtime.element(data)` or `runtime[data]`.

## Virtual helpers

Use `ConstraintHelper` to declare a virtual node. Reference this guideline with `node.leftToLeftOf('guide')`. A custom `ConstraintData` subclass can also override `isVirtual`.

```dart
const layoutWithGuide = ConstraintLayout<Item>(helpers: [
  ConstraintHelper(
    'guide',
    GuidelineConstraint(axis: AxisDir.vertical, mode: GuidelineMode.begin, value: 30),
  ),
]);
```

## Wrap items with Flow

The following tag row leaves 12 pixels at either end. As the canvas narrows, tags wrap. Subsequent items can anchor to the bottom of `tags`.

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

The available width is 176. Tags `a` and `b` occupy the first row and `c` wraps to the second. The two rows and the gap make `tags` 54 pixels high.

| `FlowWrapMode` | Arrangement |
| --- | --- |
| `none` | One row or column, the default |
| `chain` | Wrap at the available space or `maxElementsWrap` and distribute each line independently |
| `aligned` | Share column widths and row heights across the grid using the largest member in each |

- `axis: AxisDir.vertical` lays out from top to bottom. RTL mirrors horizontal positions. Configure `ChainStyle`, bias, gaps and alignment separately on each axis and use Flutter `EdgeInsets` for padding.
- With a fixed main axis, `none` and `chain` distribute remaining space among `matchConstraint` children by weight within min/max limits. Grid and wrapping modes measure these children from content. Percentages refer to the outer parent.
- A `gone` member occupies no cell. An `invisible` one keeps its cell. Flow positions members, which remain available as anchors along with the Flow itself. Each member can belong to one Flow or Placeholder and cannot also join an explicit chain.

## Switch sets, group nodes and reserve space

`ConstraintSet` overrides nodes by ID. The data’s `configure` runs first, followed by the base set and the current set. Reuse sets across `ConstraintLayout`, `GraphConstraintLayout` and `ConstraintPanel`.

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

- The last connection from a given anchor wins. To change positioning schemes, use `clearAnchor`, `clearPosition(axis: AxisDir.horizontal)` or `clearPosition()`. Clearing either axis removes a circular constraint. `clearConstraints()` resets all constraints.
- `GroupConstraint` passes group visibility to members. The last group wins when membership overlaps. Hidden nodes and incident edges leave the drawing list. `goneMargin` uses the resulting visibility.
- `PlaceholderConstraint(contentId: 'content')` moves content into a slot that wraps its fixed or intrinsic size by default. Set the slot’s size, anchors and offsets as needed. Both IDs refer to the final position. An empty slot defaults to `invisible`. Use `emptyVisibility: Visibility.gone` to collapse it.
- Unmatched set overrides are skipped. Helper members and anchor targets must exist. Data and helper IDs share a namespace. When inheriting helpers, override their settings without redeclaring their IDs.

## Measure Flutter children

`ConstraintPanel` measures intrinsic sizes, remeasures wrapping text at the solved width and reads alphabetic baselines. Override the measured baseline with `baselineOffset`. The panel wraps both axes by default and inherits `Directionality`.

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
    const ConstraintChild(id: 'title', child: fw.Text('Monthly revenue')),
    ConstraintChild(
      id: 'value',
      configure: (n) => n.startToEndOf('title', margin: 8).baselineToBaselineOf('title'),
      child: const fw.Text('¥ 12,800', style: fw.TextStyle(fontSize: 24)),
    ),
    ConstraintChild(
      id: 'description',
      configure: (n) => n.topToBottomOf('value', margin: 8).startToStartOf('title'),
      child: const fw.Text('Up 8% from last month'),
    ),
  ],
);
```

Children paint in declaration order and hit testing starts at the top. Both `invisible` and `gone` exclude children from painting, input and semantics. For `getDryLayout`, children must support dry measurement. Use `ConstraintBox` for a single chart.

## MotionLayout transitions and keyframes

The gallery includes two standalone examples under the layout section.

- [MotionLayout transitions](../../examples/lib/src/examples/views/space/motion_layout.dart) defines row, column and circular states in a `MotionScene`. Stop at the 50% keyframe to inspect path offsets, rotation, scale and opacity. Scrub, pause or reverse the transition.
- [Constraints and keyframes](../../examples/lib/src/examples/views/space/constraint_layout.dart) shares a controller across six layouts, Graviz shapes, graph links and Flutter labels.

After `flutter pub get` at the repository root, run these commands from this package directory. Substitute `constraint_layout.dart` for the second example.

```sh
cd ../../examples
flutter run -t lib/src/examples/views/space/motion_layout.dart
```

### Animate on a change of ConstraintSet

Keep stable `ConstraintSet` instances in `State` or another reusable location. The initial layout appears immediately. Changing the instance animates from the current frame. Interruptions preserve current geometry and visual attributes. Only completed transitions fire `onEnd`.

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

### Control playback and multiple states

Create the controller in a `State` with `SingleTickerProviderStateMixin` and call `controller.dispose()` when finished. Views sharing a controller solve their own sizes. Use `MotionLayout.controlled(controller: controller, children: ...)` or pass `motion` directly to `ConstraintPanel`.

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

| Call | Behavior |
| --- | --- |
| `controller.transitionToState('center')` | Prefer a direct transition, then the reverse of an opposite transition, then scene defaults |
| `controller.transitionTo(nextSet)` | Start from the current frame with optional duration, curve and keyframes |
| `controller.play(slide)` | Restart a transition at its beginning |
| `controller.progress = 0.4` | Stop and seek to 40% |
| `controller.animateTo(0.8)` | Play from the current position to 80% |
| `controller.stop()`, `forward()`, `reverse()` | Pause or resume in either direction |
| `controller.animation` | Observe progress and status. Playback methods return a Flutter `TickerFuture` |

For example, call `controller.transitionToState('right')` in a button callback. Scene transitions must use the same set instances as `states`. For a single transition, `MotionController(vsync: this, transition: slide)` starts at progress zero. `MotionController.at(vsync: this, constraintSet: left)` starts at a stationary layout.

### Keyframe rules

- `MotionKeyframe` positions are strictly between 0 and 1. The transition supplies both endpoints. Positions must be unique, but declaration order is flexible. Put simultaneous targets in one `targets` map.
- `MotionKeyframe(.4, constraintSet: middle)` solves an intermediate layout with Flow, Group, Placeholder, chains or barriers. Use `targets` in the same frame for individual attributes or paths. Target real content IDs. Helpers participate only in solving.
- `MotionKey` supports `left`, `top`, `width`, `height`, `translationX`, `translationY`, clockwise `rotation` in degrees, `scaleX`, `scaleY` and `opacity`. Measurements use logical pixels. Positions interpolate by center. Scaling and rotation pivot around the center. Opacity-only keys leave the position track intact.
- For `percentX` and `percentY`, `MotionPosition.deltaRelative` uses the horizontal and vertical displacement between endpoints. `parentRelative` uses the space left after subtracting the node size. In `pathRelative`, X follows the path and positive Y points along `(-dy, dx)` in screen coordinates. Choose percentage or absolute positioning per node and frame.
- Segments use the incoming keyframe’s `curve` or the transition curve. Zero opacity or scale hides the content. `invisible` fades out while preserving size. `gone` also animates to zero size.
- Playback interpolates between solved frames. Anchors, baselines and barriers hold at those frames. Supply an intermediate `constraintSet` for an exact waypoint. Size, content and layout changes trigger measurement again.

### Animate Graviz marks

Use `.animated(controller)` for a mark’s `layoutTransform` or a graph’s `layout`. Create one adapter per mark and share the controller. State changes preserve the chart. Graphs update link endpoints and hide edges incident to hidden vertices.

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

`resolveMotion` precomputes the timeline for repeated sampling. `halfway` is the badge at 50% progress.

States apply after data and base layout configuration. Call `clearPosition()` before applying conflicting anchors. Keep IDs stable and use `gone()` or `invisible()` for entering and leaving. Marks own data and painting. `ConstraintBox` measures static input. Use `MotionLayout` if the Flutter container itself needs to animate.

## Layout reference

- Position relative to left, right, top, bottom, start, end, center, baseline or a circular anchor.
- Size using fixed, wrap, constrained wrap, match constraint, match parent, percentage, min/max and aspect ratio.
- Use visible, invisible, gone and gone margins.
- Helpers include Guideline, Barrier, Chain, Flow, Group and Placeholder.
- Chains support spread, spreadInside, packed, member weights and RTL head resolution.

`wrap` uses intrinsic size. `wrapWidth(constrained: true)` and `wrapHeight(constrained: true)` permit shrinking. A match-constraint axis missing an opposing anchor falls back to intrinsic size within min/max bounds unless a ratio, percentage or chain supplies size.

`gone` consumes no size. `invisible` reserves it. Flow and Placeholder contribute their own bounds to wrap measurements. Other virtual nodes contribute through the content anchored to them. Use `node.wrapBehaviorInParent(WrapBehavior.skipped)` for overlays that should remain available as anchors without enlarging the parent. Other choices are `horizontalOnly`, `verticalOnly` and the default `included`. An axis with only percentages or match constraints and no intrinsic size can collapse to zero. Set an independent minimum size.

Set `textDirection: TextDirection.rtl` for RTL. Vertical guidelines mirror by default. Disable mirroring with `useRtl: false` in `GuidelineConstraint`. Set `horizontalChainStyle()` or `verticalChainStyle()` on the chain head and `horizontalWeight()` or `verticalWeight()` on members.

## Graphs and the underlying engine

In `GraphMark(layout: GraphConstraintLayout(...))`, configure vertices with `configure(vertex, node)`. Graph `helpers` accepts low-level node templates. Use `constraintSet.helpers` for declarative helpers. Read parent size from `ConstraintGraphLayoutRuntime.parentSize`.

Use `ConstraintEngine`, `ConstraintNode.virtual('id').constrain(...)` and helper constructors directly for low-level control. After editing nodes in place, call `flush()` to solve again. The data-oriented entry point requires `ConstraintData`.

## Limits

Declare constraints, keyframes and transitions in Dart. Android XML parsing, KeyCycle, KeyTimeCycle, KeyTrigger, OnSwipe configuration and Group elevation are unsupported. Flutter gestures can set controller progress. Flow wrapping and child remeasurement are iterative. Avoid circular dependencies between container and child dimensions. If the solver throws `StateError` because measurement does not stabilize, give the affected axis a definite size.

Related Android concepts include [ConstraintLayout](https://developer.android.com/reference/androidx/constraintlayout/widget/ConstraintLayout), [Flow](https://developer.android.com/reference/androidx/constraintlayout/helper/widget/Flow), [Group](https://developer.android.com/reference/androidx/constraintlayout/widget/Group), [Placeholder](https://developer.android.com/reference/androidx/constraintlayout/widget/Placeholder), [ConstraintSet](https://developer.android.com/reference/androidx/constraintlayout/widget/ConstraintSet) and [KeyPosition](https://developer.android.com/training/constraint-layout/motionlayout/ref/keyposition).

## License

[BSD-3-Clause](LICENSE)
