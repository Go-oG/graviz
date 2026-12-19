// Run in a macOS Flutter Release application with benchmark/run_macos.py.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerHoverEvent;
import 'package:flutter/widgets.dart' as fw;
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef _Runtime = TreeLayoutRuntime<int, Rect2LayoutAttr, LineLayoutAttr>;

// A layout may commit after paint in the same frame. Wait for an actual draw
// of that runtime before timing its raster completion or issuing the next fold.
class _View extends TreeView<int> {
  _View(super.context, super.mark);
  Object? painted;
  @override
  void onDraw(Canvas2 canvas) {
    super.onDraw(canvas);
    if (isKeyframeReady) painted = renderData;
  }
}

class _Mark extends TreeMark<int> {
  _Mark({
    required super.layout,
    required super.dataProvider,
    super.expansionController,
    super.minSubtreeExtent,
    super.id,
    super.drawEdge,
  });

  @override
  MarkView asView(Context context) => _View(context, this);
}

// The runner can supply the optional visible-row provider on revisions that
// support it. The default benchmark uses the same data source on all revisions.
typedef ProviderFactory = TreeDataProvider<int> Function(Tree<int>, TreeExpansionController<int>);

final _binding = fw.WidgetsFlutterBinding.ensureInitialized();
final _timings = <int, ui.FrameTiming>{};
int get _frame => ui.PlatformDispatcher.instance.frameData.frameNumber;
int _setting(String key, int fallback) => int.tryParse(Platform.environment[key] ?? '') ?? fallback;
double get _rss => ProcessInfo.currentRss / 1048576;
double get _peak => ProcessInfo.maxRss / 1048576;
void _log(String name, Map<String, Object?> fields) =>
    stdout.writeln('BENCH ${jsonEncode({'phase': name, ...fields})}');
String _id(TreeNode<int> node) => node.data.toString();

class _Layout extends TidyTreeLayout<int> {
  _Layout() : super.uniform(nodeGap: 12, levelGap: 42, fitMode: TreeFitMode.none);
  final nodesUs = <int>[];
  final layoutUs = <int>[];

  @override
  List<Rect2LayoutAttr> layoutNodes(CoreMarkView view, _Runtime layout) {
    final timer = Stopwatch()..start();
    final attrs = super.layoutNodes(view, layout);
    nodesUs.add(timer.elapsedMicroseconds);
    return attrs;
  }

  @override
  void onLayout(CoreMarkView view, _Runtime layout, LayoutCallback callback) {
    final timer = Stopwatch()..start();
    super.onLayout(view, layout, callback);
    layoutUs.add(timer.elapsedMicroseconds);
  }
}

Future<void> _frames(int count) async {
  for (var i = 0; i < count; i++) {
    await _binding.endOfFrame;
  }
}

Future<void> _waitUntil(bool Function() ready) async {
  for (var i = 0; i < 240; i++) {
    await _binding.endOfFrame;
    if (ready()) return;
  }
  throw StateError('Chart did not reach the requested state');
}

class _Phase {
  final String name;
  final List<int> frames = [];
  final List<int> intervalUs = [];
  final List<int> actionUs = [];
  _Phase(this.name);

  Future<void> run(int count, void Function(int) action, {bool Function()? ready}) async {
    await _frames(3);
    frames.add(_frame);
    final clock = Stopwatch()..start();
    for (var i = 0; i < count; i++) {
      final start = clock.elapsedMicroseconds;
      action(i);
      actionUs.add(clock.elapsedMicroseconds - start);
      if (ready == null) {
        await _binding.endOfFrame;
      } else {
        await _waitUntil(ready);
      }
      intervalUs.add(clock.elapsedMicroseconds - start);
      frames.add(_frame);
    }
    _log('${name}UI', {'elapsedUs': clock.elapsedMicroseconds, 'rss': _rss, 'peak': _peak});
  }

  void report() {
    final matched = [for (final id in frames) ?_timings[id]];
    if (matched.length != frames.length) {
      throw StateError(
        'Missing raster timestamps in $name ${matched.length}/${frames.length}, '
        'frame IDs ${frames.first}..${frames.last}, timing IDs ${_timings.keys.firstOrNull}..${_timings.keys.lastOrNull}',
      );
    }
    int finish(ui.FrameTiming t) => t.timestampInMicroseconds(ui.FramePhase.rasterFinish);
    final gaps = [for (var i = 1; i < matched.length; i++) finish(matched[i]) - finish(matched[i - 1])];
    final span = finish(matched.last) - finish(matched.first);
    final actual = _timings.keys.where((id) => id > frames.first && id <= frames.last).length;
    _log(name, {
      'updates': gaps.length,
      'rasterFrames': actual,
      'elapsedUs': span,
      'fps': gaps.length * 1e6 / span,
      'rasterFps': actual * 1e6 / span,
      'gapUs': gaps,
      'actionUs': actionUs,
      'uiIntervalUs': intervalUs,
      'buildUs': [for (final t in matched.skip(1)) t.buildDuration.inMicroseconds],
      'rasterUs': [for (final t in matched.skip(1)) t.rasterDuration.inMicroseconds],
    });
  }
}

Future<void> _run(ProviderFactory? provider) async {
  _binding.addTimingsCallback((list) {
    for (final timing in list) {
      _timings[timing.frameNumber] = timing;
    }
  });
  final size = _setting('TREE_N', 10000);
  final depth = _setting('TREE_DEPTH', -1);
  final count = _setting('TREE_FRAMES', 72);
  final folds = _setting('TREE_FOLDS', depth >= 0 ? 32 : 8);
  final lod = _setting('TREE_LOD', 32);
  fw.runApp(const fw.ColoredBox(color: ui.Color(0xfff6f8fa)));
  await _frames(8);
  final display = ui.PlatformDispatcher.instance.views.first.display;
  _log('start', {
    'n': size,
    'depth': depth,
    'lod': lod,
    'rss': _rss,
    'refreshHz': display.refreshRate,
    'scale': display.devicePixelRatio,
    'pid': pid,
  });
  final tree = Tree<int>()..add(null, 0);
  for (var i = 1; i < size; i++) {
    tree.add((i - 1) ~/ 4, i);
  }
  final branch = tree.getNode(1)!;
  final expansion = TreeExpansionController<int>(nodeIdGetter: _id, initialDepth: depth < 0 ? null : depth);
  final layout = _Layout();
  final hover = TreeRelationHighlightInteraction<int>(dimOthers: true);
  final source = provider?.call(tree, expansion) ?? ConstTreeDataProvider(tree, idGetter: _id);
  final mark = _Mark(
    id: 'tree',
    layout: layout,
    dataProvider: source,
    expansionController: expansion,
    minSubtreeExtent: lod.toDouble(),
    drawEdge: true,
  );
  final option = ChartOption(
    marks: [mark],
    coord: [CustomCoord()],
    interactions: [hover],
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    toolTip: null,
  );
  final rssTree = _rss;
  final cold = Stopwatch()..start();
  fw.runApp(
    fw.Directionality(
      textDirection: ui.TextDirection.ltr,
      child: fw.ColoredBox(
        color: const ui.Color(0xfff6f8fa),
        child: fw.Center(child: fw.SizedBox(width: 720, height: 400, child: Chart(option))),
      ),
    ),
  );
  _View? chart;
  await _waitUntil(() {
    chart = option.context?.viewManager.markViewMap.values.whereType<_View>().firstOrNull;
    return chart?.isKeyframeReady == true && chart?.renderData != null && identical(chart?.painted, chart?.renderData);
  });
  cold.stop();
  final view = chart!;
  final camera = view.coord.worldCamera!;
  final initial = view.renderData!.renderNodes.length;
  if (depth < 0 && initial != size) throw StateError('Expected $size nodes, saw $initial');
  await _frames(6);
  _log('ready', {
    'size': [view.width, view.height],
    'rssTree': rssTree,
    'rss': _rss,
    'peak': _peak,
    'readyUs': cold.elapsedMicroseconds,
    'nodesUs': layout.nodesUs.first,
    'layoutUs': layout.layoutUs.first,
    'onDemand': provider != null,
    'materialized': view.renderData!.vertexNodeMap.length,
    'visible': initial,
  });
  final zoom = _Phase('zoom'), move = _Phase('hover'), toggle = _Phase('fold');
  camera.scrollTo(const ui.Offset(-36, -12));
  await _frames(4);
  await zoom.run(count, (i) {
    final scale = 0.9 + 0.52 * math.cos(2 * math.pi * i / 24);
    if (!camera.zoomAtView(scale)) throw StateError('Zoom was ignored');
  });
  camera.zoomAtView(1);
  camera.scrollTo(const ui.Offset(-36, -12));
  await _frames(4);
  final tester = TreeHitTester<int>();
  final targets = <ui.Offset>[];
  for (final element in view.searchElementsInViewport().whereType<LeafElement>()) {
    final position = view.localToGlobal(element.boundary.boxCenter, includeScroll: true);
    if (!view.globalBox.deflate(8).contains(position)) continue;
    if (tester.hitTest([view], position) is TreeNodeHitResult<int>) targets.add(position);
    if (targets.length >= 12) break;
  }
  final gap = view.globalBox.topLeft + const ui.Offset(4, 4);
  if (targets.length < 2 || tester.hitTest([view], gap) != null) {
    throw StateError('Invalid pointer trace ${targets.length}');
  }
  _log('trace', {
    'targets': targets.length,
    'gap': [gap.dx, gap.dy],
  });
  await move.run(count, (i) {
    final position = i % 4 == 3 ? gap : targets[i % targets.length];
    hover.onHoverUpdate(
      option.context!,
      GestureEvent(
        type: GestureType.hoverMove,
        rawEvent: PointerHoverEvent(position: position),
      ),
    );
  });
  hover.clear();
  await _frames(4);
  var revisions = 0;
  void changed() => revisions++;
  view.layoutChanges.addListener(changed);
  var before = 0;
  final visible = <int>[];
  final coldCount = layout.layoutUs.length;
  await toggle.run(
    folds,
    (i) {
      view.painted = null;
      before = revisions;
      if (!expansion.toggle(branch)) throw StateError('Fold ignored');
    },
    ready: () {
      if (revisions == before || !view.isKeyframeReady || !identical(view.painted, view.renderData)) return false;
      final n = view.renderData!.renderNodes.length;
      if ((visible.length.isOdd && n != initial) || (visible.length.isEven && n >= initial)) {
        throw StateError('Wrong visible node count $n');
      }
      visible.add(n);
      return true;
    },
  );
  view.layoutChanges.removeListener(changed);
  _log('foldLayout', {
    'visible': visible,
    'nodesUs': layout.nodesUs.skip(coldCount).toList(),
    'layoutUs': layout.layoutUs.skip(coldCount).toList(),
  });
  await _frames(4);
  // Release engines batch their timing callbacks. Drain the batch outside the phase.
  for (var i = 0; i < 50 && !_timings.containsKey(toggle.frames.last); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 45));
    await _frames(1);
  }
  for (final measurement in [zoom, move, toggle]) {
    measurement.report();
  }
  final snapshot = _rss, peak = _peak;
  final data = view.renderData! as _Runtime;
  final start = layout.nodesUs.length;
  for (var i = 0; i < 12; i++) {
    final attrs = layout.layoutNodes(view, data);
    if (attrs.length != initial || !attrs.first.center.isFinite) throw StateError('Incomplete warm layout');
  }
  _log('done', {'rss': snapshot, 'peak': peak, 'warmUs': layout.nodesUs.skip(start + 2).toList()});
}

Future<void> main() => benchmark();

Future<void> benchmark([ProviderFactory? provider]) async {
  fw.FlutterError.onError = (details) {
    stderr.writeln(details.toString());
    exit(2);
  };
  try {
    await _run(provider);
    await stdout.flush();
    exit(0);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    exit(1);
  }
}
