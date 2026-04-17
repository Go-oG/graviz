import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  test('同一帧保留全部脏区域且不恢复调用方状态', () {
    final node = _Node(_Context())..opacity = 0.5;
    node.initialize();
    const a = Rect.fromLTWH(0, 0, 2, 2);
    const b = Rect.fromLTWH(8, 8, 2, 2);
    node.dirty(a);
    node.dirty(b);
    final recorder = PictureRecorder();
    final raw = Canvas(recorder)..save();
    final count = raw.getSaveCount();
    node.draw(Canvas2.from(() {}, raw));
    expect(raw.getSaveCount(), count);
    expect(node.consumed, unorderedEquals([a, b]));
    raw.restore();
    recorder.endRecording().dispose();
    node.dispose();
  });

  test('DiffLayout 在布局失效后不提交动画结果', () async {
    final element = _Element(_Context());
    final completer = Completer<void>();
    var started = false;
    final layout = DiffLayout<MarkElement>(
      view: _View(),
      oldNodeList: const <MarkElement>[],
      newNodeList: [element],
      onLayout: (_) => completer.future,
      onAnimateFrameUpdate: (_, _, _, _) {},
      removeDataCall: (_) {},
      optionFun: (_) => null,
      onAnimateStart: (_) => started = true,
      onAnimateEnd: (_) {},
      isActive: () => false,
    );

    final future = layout.layout();
    completer.complete();
    final nodes = await future;

    expect(nodes, isEmpty);
    expect(started, false);
    element.dispose();
  });

  test('内容脏区超过上限时全量失效且不受节点偏移和滚动影响', () {
    final node = _Node(_Context())..initialize(const Offset(50, 60));
    node.scrollX = 1000;
    node.scrollY = 1000;
    for (var i = 0; i < 300; i++) {
      node.dirty(Rect.fromLTWH(1000 + (i % 10).toDouble(), 1000 + (i ~/ 10).toDouble(), 1, 1));
    }
    final recorder = PictureRecorder();
    final canvas = Canvas2.from(() {}, Canvas(recorder));
    node.draw(canvas);
    expect(node.fullInvalidations, 1);
    expect(node.consumed, isEmpty);
    node.dirty(const Rect.fromLTWH(1000, 1000, 1, 1));
    node.draw(canvas);
    expect(node.fullInvalidations, 1);
    expect(node.consumed, [const Rect.fromLTWH(1000, 1000, 1, 1)]);
    recorder.endRecording().dispose();
    node.dispose();
  });

  test('旧异步 Shape 不覆盖新结果并释放过期资源', () async {
    final element = _Element(_Context());
    final view = _View();
    final first = element.syncShape(view);
    final second = element.syncShape(view);
    final current = _Shape();
    element.requests[1].complete(current);
    await second;
    final stale = _Shape();
    element.requests[0].complete(stale);
    await first;
    expect(element.shape, same(current));
    expect(stale.disposed, isTrue);
    final pending = element.syncShape(view);
    element.dispose();
    final late = _Shape();
    element.requests[2].complete(late);
    await pending;
    expect(late.disposed, isTrue);
  });
  test('旧异步样式不会覆盖较新的样式', () async {
    final element = _Element(_Context());
    final first = element.syncStyle();
    final second = element.syncStyle();
    const current = PaintStyle.fill(fillColor: Color(0xFF00FF00));
    element.styles[1].complete(current);
    await second;
    element.styles[0].complete(const PaintStyle.fill(fillColor: Color(0xFFFF0000)));
    await first;
    expect(element.style, same(current));
    element.dispose();
  });
}

class _Context extends Fake implements Context {}

class _View extends Fake implements MarkView {}

class _Node extends ViewNode {
  _Node(super.context);

  List<Rect> consumed = [];
  int fullInvalidations = 0;

  void initialize([Offset offset = Offset.zero]) => setBounds(offset, const Size(10, 10));

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) {
    if(dirtyArea.isFull){
      fullInvalidations++;
    }else{
      consumed = dirtyArea.dirtyList;
    }
  }

  void dirty(Rect rect) => markDirtyRegions([rect]);

}

class _Element extends MarkElement {
  _Element(super.context);

  final requests = <Completer<Shape>>[];
  final styles = <Completer<PaintStyle>>[];

  @override
  String get id => 'test';

  @override
  Mark get mark => throw UnimplementedError();

  @override
  void applyStateResolver() {}

  @override
  Future<Shape> onSyncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) {
    final request = Completer<Shape>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<PaintStyle> onSyncStyle() {
    final request = Completer<PaintStyle>();
    styles.add(request);
    return request.future;
  }

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;
}

class _Shape extends RectShape {
  _Shape() : super(left: 0, top: 0, right: 10, bottom: 10);
  bool disposed = false;

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
