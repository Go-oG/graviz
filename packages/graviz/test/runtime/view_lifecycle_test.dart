import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('测量与布局失败后可以重试，尺寸变化仍触发布局通知', () {
    final node = _Node(_Context());
    const small = MeasureSpec.exactly(10);
    const large = MeasureSpec.exactly(20);
    node.failMeasure = true;
    expect(() => node.measure(LayoutReason.other, small, small), throwsStateError);
    expect(node.markSelfDirtyLayout(LayoutReason.other), isTrue);
    node.failMeasure = false;
    node.measure(LayoutReason.other, small, small);
    node.failLayout = true;
    expect(() => node.layout(LayoutReason.other, 0, 0, 10, 10), throwsStateError);
    expect(node.markSelfDirtyLayout(LayoutReason.other), isTrue);
    node.failLayout = false;
    node.layout(LayoutReason.other, 0, 0, 10, 10);
    node.measure(LayoutReason.other, large, large);
    node.layout(LayoutReason.other, 0, 0, 20, 20);
    expect(node.changed, isTrue);
    expect(node.sizeChanges.last, (const Size(10, 10), const Size(20, 20)));
    node.dispose();
  });

  test('布局中的请求合并后传播，保留强制布局原因', () async {
    final parent = _Parent();
    final node = _Node(_Context())..parent = parent;
    node.duringLayout = () {
      node.requestLayout(LayoutReason.other);
      node.requestLayout(LayoutReason.dataChange);
      node.requestLayout(LayoutReason.coordZoom);
    };
    node.layout(LayoutReason.firstLayout, 0, 0, 10, 10);
    expect(parent.requests, isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(parent.requests, [LayoutReason.dataChange]);
    node.dispose();
  });

  test('绘制不会消除待执行的测量和布局', () {
    final node = _Node(_Context());
    const spec = MeasureSpec.exactly(10);
    node.measure(LayoutReason.other, spec, spec);
    node.layout(LayoutReason.other, 0, 0, 10, 10);
    final version = node.layoutVersion;
    node.markSelfDirtyLayout(LayoutReason.other);
    _draw(node);
    node.layout(LayoutReason.other, 0, 0, 10, 10);
    expect(node.layoutVersion, version + 1);
    node.measure(LayoutReason.other, spec, spec);
    _draw(node);
    node.layout(LayoutReason.other, 0, 0, 10, 10);
    expect(node.layoutVersion, version + 2);
    node.dispose();
  });

  test('局部重绘递增版本，全量重绘使已有缓存失效', () {
    final view = _newView();
    final version = view.paintVersion;
    view.repaint(dirty: [const Rect.fromLTWH(10, 10, 2, 2)]);
    expect(view.paintVersion, version + 1);
    _draw(view);
    expect(view.consumed!.isFull, false);
    expect(view.consumed!.dirtyList, [const Rect.fromLTWH(10, 10, 2, 2)]);
    view.repaint();
    _draw(view);
    expect(view.consumed!.isFull, isTrue);
  });

  test('旧异步重建和旧结束回调不能提交新布局', () async {
    final view = _newView();
    final old = _element(view, 'old')..shapeGate = Completer<void>();
    final current = _element(view, 'current');
    view.start([old]);
    final oldCallback = view.callback;
    final pending = oldCallback.rebuildShapes();
    await Future<void>.delayed(Duration.zero);
    view.start([current]);
    await view.callback.rebuildShapes();
    final version = view.visualVersion;
    old.shapeGate!.complete();
    await pending;
    oldCallback.layoutEnd();
    expect(view.visualVersion, version);
    expect(view.getAllElements().single, same(current));
    expect(view.isKeyframeReady, false);
    var notifications = 0;
    view.addKeyframeListener(() => notifications++);
    view.callback.layoutEnd();
    expect(view.isKeyframeReady, isTrue);
    expect(notifications, 1);
  });

  test('单标签更新遵守全局数量限制，空候选清理旧标签', () {
    final view = _newView(label: _labels(maxVisibleCount: 1));
    final first = _element(view, 'first');
    final second = _element(view, 'second')..drawOrder = 1;
    view.start([first, second]);
    view.callback.layoutEnd();
    view.syncElementLabel(second);
    expect(first.labels, hasLength(1));
    expect(second.labels, isEmpty);
    view.syncElementLabels(const []);
    expect(first.labels, isEmpty);
  });

  test('相等的新旧元素按实例管理标签资源', () {
    final view = _newView(label: _labels(maxVisibleCount: 2));
    final first = _element(view, 'same');
    final second = _element(view, 'same');
    view.start([first, second]);
    view.callback.layoutEnd();
    expect(first.labels, hasLength(1));
    expect(second.labels, hasLength(1));
    view.syncElementLabels([second]);
    expect(first.labels, isEmpty);
    expect(second.labels, hasLength(1));
  });

  test('节点和边标签开关独立，禁用标签不占用配额', () {
    final view = _newView(label: _labels(maxVisibleCount: 1));
    final node = _element(view, 'node');
    final edge = _element(view, 'edge')..drawOrder = 1;
    view.nodeLabels = false;
    view.start([node], edges: [edge]);
    view.callback.layoutEnd();
    expect(node.labels, isEmpty);
    expect(edge.labels, hasLength(1));
    view.nodeLabels = true;
    view.edgeLabels = false;
    view.syncElementLabels([node, edge]);
    expect(node.labels, hasLength(1));
    expect(edge.labels, isEmpty);
  });

  test('样式扩大绘制边界后刷新索引，过期任务不重新插入旧元素', () async {
    final view = _newView();
    final element = _element(view, 'old');
    view.start([element]);
    view.callback.layoutEnd();
    const outside = Rect.fromLTWH(-5, 10, 2, 2);
    expect(view.elementStore.search(outside), isEmpty);
    element.nextStyle = const PaintStyle.stroke(strokeWidth: 40);
    view.onThemeChange(ChartTheme.light, ChartTheme.dark);
    expect(view.elementStore.search(outside), contains(element));

    element.styleGate = Completer<PaintStyle>();
    view.onThemeChange(ChartTheme.light, ChartTheme.dark);
    final current = _element(view, 'current');
    view.start([current]);
    view.callback.layoutEnd();
    final version = view.visualVersion;
    element.styleGate!.complete(const PaintStyle.stroke(strokeWidth: 80));
    await Future<void>.delayed(Duration.zero);
    expect(view.elementStore.values().single, same(current));
    expect(view.visualVersion, version);
  });

  test('主题刷新同步标签并用最终标签边界更新索引', () {
    final view = _newView(label: DataLabel(text: (e) => LabelData([LabelItem(e.id)])));
    final element = _element(view, 'theme');
    view.start([element]);
    view.callback.layoutEnd();
    final oldBounds = element.paintBounds;
    final theme = ChartTheme.dark.copyWith(labelStyle: const LabelStyle(textScale: 3));
    view.context.option.updateTheme(theme);
    var notifications = 0;
    view.addKeyframeListener(() => notifications++);
    view.onThemeChange(ChartTheme.light, theme);
    expect(element.labels.single.labelStyle, theme.labelStyle);
    expect(element.paintBounds, isNot(oldBounds));
    expect(view.elementStore.getBounds(element), element.paintBounds);
    expect(notifications, 1);
  });

  test('相同元素只刷新索引，替换相等实例时重新绑定', () {
    final view = _newView();
    final element = _element(view, 'same');
    view.start([element]);
    view.callback.layoutEnd();
    final store = view.elementStore;
    final repaint = element.repaintFun;
    element.shape = RectShape(left: 50, top: 50, right: 60, bottom: 60);
    view.setNodeSet([element]);
    expect(view.elementStore, same(store));
    expect(element.repaintFun, same(repaint));
    expect(store.search(const Rect.fromLTWH(52, 52, 1, 1)), contains(element));
    expect(store.search(const Rect.fromLTWH(12, 12, 1, 1)), isEmpty);
    final replacement = _element(view, 'same');
    view.setNodeSet([replacement]);
    expect(view.elementStore, isNot(same(store)));
    expect(element.repaintFun, isNull);
    expect(replacement.repaintFun, isNotNull);
  });

  test('停止等待中的静态布局后旧回调不能提交或注册动画', () async {
    final view = _newView(coreLayout: true);
    view.start([_element(view, 'pending')]);
    final callback = view.testLayout.pendingCallback;
    view.cancelLayoutRun();
    final version = view.visualVersion;
    callback.layoutEnd();
    await Future<void>.delayed(Duration.zero);
    expect(callback.active, false);
    expect(view.visualVersion, version);
    expect(view.animationBatches, 0);
    expect(view.isKeyframeReady, false);
  });

  test('静态布局形状失败不提交关键帧，重试仍通过扩展点构建', () async {
    final layout = _StaticLayout();
    final view = _newView(coreLayout: true, layout: layout);
    final element = _element(view, 'failure')..shapeGate = Completer<void>();
    view.start([element]);
    await Future<void>.delayed(Duration.zero);
    element.shapeGate!.completeError(StateError('shape failed'));
    await Future<void>.delayed(Duration.zero);
    expect(view.isKeyframeReady, false);
    expect(view.isInAnimation, false);
    expect(view.animationBatches, 0);
    element.shapeGate = null;
    view.start([element]);
    await Future<void>.delayed(Duration.zero);
    expect(view.shapeBuilds, 2);
    expect(view.isKeyframeReady, isTrue);
  });
}

DataLabel _labels({int? maxVisibleCount}) => DataLabel(
  maxVisibleCount: maxVisibleCount,
  text: (element) => LabelData([LabelItem(element.id)]),
  style: (_) => const LabelStyle(),
);

_View _newView({DataLabel? label, bool coreLayout = false, _Layout? layout}) {
  final context = _Context();
  final testLayout = layout ?? _Layout();
  final mark = PointMark<Object?>(
    encoders: const [],
    dataProvider: ConstDataProvider<Object?>(const []),
    layoutTransform: testLayout,
    animation: AnimationSpec.none,
    label: label,
  );
  final view = _View(context, mark, testLayout)..useCoreLayout = coreLayout;
  addTearDown(view.dispose);
  return view;
}

_Element _element(_View view, String id) {
  final element = _Element(view.context, view.mark, id);
  addTearDown(element.dispose);
  return element;
}

void _draw(ViewNode view) {
  final recorder = PictureRecorder();
  view.draw(Canvas2.from(() {}, Canvas(recorder)));
  recorder.endRecording().dispose();
}

class _Context extends Fake implements Context {
  @override
  final option = ChartOption(marks: const []);

  @override
  final actionDispatcher = ActionDispatcher();

  @override
  late final dataManager = DataManager(this, option);
}

class _Parent extends Fake implements ViewParent {
  final requests = <LayoutReason>[];

  @override
  void requestLayout(LayoutReason reason) => requests.add(reason);
}

class _Node extends ViewNode {
  bool failMeasure = false;
  bool failLayout = false;
  bool changed = false;
  void Function()? duringLayout;
  final sizeChanges = <(Size, Size)>[];

  _Node(super.context);

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    if (failMeasure) throw StateError('measure');
    return super.onMeasure(reason, widthSpec, heightSpec);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    if (failLayout) throw StateError('layout');
    this.changed = changed;
    duringLayout?.call();
  }

  @override
  void onSizeChange(Size oldSize, Size newSize) => sizeChanges.add((oldSize, newSize));
}

class _View extends CoreMarkView<List<Object?>, Object?, MarkLayoutRuntime, PointMark<Object?>> {
  final _Layout testLayout;
  late LayoutCallback callback;
  bool useCoreLayout = false;
  int shapeBuilds = 0;
  int animationBatches = 0;
  bool nodeLabels = true;
  bool edgeLabels = true;
  DirtyArea? consumed;

  _View(super.context, super.mark, this.testLayout) {
    setBounds(Offset.zero, const Size(100, 100));
  }

  void start(List<MarkElement> nodes, {List<MarkElement> edges = const []}) {
    testLayout.nodes = nodes;
    testLayout.edges = edges;
    layout(LayoutReason.dataChange, 0, 0, 100, 100);
  }

  @override
  void onLayoutData(MarkLayoutRuntime data, LayoutReason reason) {
    if (useCoreLayout) {
      super.onLayoutData(data, reason);
    } else {
      callback = createLayoutCallback(reason);
    }
  }

  @override
  Future<void> onBuildShapeAndStyle(LayoutReason reason) async {
    shapeBuilds++;
    await super.onBuildShapeAndStyle(reason);
  }

  @override
  void addAnimations(Iterable<AnimNode> animations) => animationBatches++;

  @override
  CoordView get coord => _Coord();

  @override
  bool get drawsNodeLabels => nodeLabels;

  @override
  bool get drawsEdgeLabels => edgeLabels;

  @override
  bool get enableTileCache => false;

  @override
  Clipper? get clipper => null;

  @override
  void onDraw(Canvas2 canvas) {}

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) => consumed = dirtyArea;

  @override
  FutureOr<void> updateNodeShape(MarkElement node) => (node as _Element).shapeGate?.future;
}

class _Coord extends Fake implements CoordView {
  @override
  Offset get contentScale => const Offset(1, 1);

  @override
  Rect get visibleContentRect => const Rect.fromLTWH(0, 0, 100, 100);

  @override
  Rect transformContentDirtyRect(Rect rect) => rect;
}

class _Layout extends MarkLayout<List<Object?>, Object?, Object?, MarkLayoutRuntime> {
  late LayoutCallback pendingCallback;
  List<MarkElement> nodes = [];
  List<MarkElement> edges = [];

  @override
  bool get isDynamicLayout => false;

  @override
  MarkLayoutRuntime invert(
    Context context,
    Mark mark,
    List<Object?> data,
    List<LeafElement> nodeList,
    MarkLayoutRuntime? oldDR,
  ) => MarkLayoutRuntime(
    mark: mark,
    data: data,
    context: context,
    sourceElementList: nodeList,
    vertexElementList: nodes,
    edgeElementList: edges,
  );

  @override
  void doLayout(CoreMarkView view, MarkLayoutRuntime dr, LayoutCallback refresher) => pendingCallback = refresher;
}

class _StaticLayout extends _Layout with StaticLayoutMixin<List<Object?>, Object?, Object?, MarkLayoutRuntime> {
  @override
  void onLayout(CoreMarkView view, MarkLayoutRuntime dr, LayoutCallback callback) {}
}

class _Element extends MarkElement {
  @override
  final Mark mark;
  @override
  final String id;
  Completer<void>? shapeGate;
  Completer<PaintStyle>? styleGate;
  PaintStyle nextStyle = const PaintStyle.fill(fillColor: Color(0xFFFF0000));

  _Element(super.context, this.mark, this.id) {
    shape = RectShape(left: 10, top: 10, right: 20, bottom: 20);
    style = nextStyle;
  }

  @override
  void applyStateResolver() {}

  @override
  FutureOr<PaintStyle> onSyncStyle() => styleGate?.future ?? nextStyle;

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;

  @override
  bool operator ==(Object other) => other is _Element && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
