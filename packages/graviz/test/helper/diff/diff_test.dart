import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  group('DiffLayout 正确性与性能回归', () {
    test('不同 speed 与同总时长多组并发时，等待所有分组完成才触发结束与释放暂留图形', () async {
      final ctx = _FakeContext();
      final addElem = _TestElement(ctx, 'add', EmptyShape());
      final updateBegin = _TrackedShape(0, 0, 10, 10);
      final updateEnd = _TrackedShape(40, 0, 50, 10);
      final updateElem = _TestElement(ctx, 'update', updateBegin);
      final removeElem = _TestElement(ctx, 'remove', _TrackedShape(80, 0, 90, 10));

      var startCount = 0;
      var endCount = 0;
      final frameAllSnapshots = <(DiffType, double, List<String>)>[];

      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [updateElem, removeElem],
        newNodeList: [addElem, updateElem],
        onLayout: (nodes) {
          addElem.shape = _TrackedShape(0, 20, 10, 30);
          updateElem.shape = updateEnd;
        },
        onAnimateFrameUpdate: (t, type, animNodes, allNodes) {
          frameAllSnapshots.add((type, t, [for (final n in allNodes) n.id]));
        },
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 100), speed: 1.0),
          exit: AnimData(animation: FadeOutAnimation(), duration: Duration(milliseconds: 100), speed: 1.0),
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100), speed: 0.5),
        ),
        onAnimateStart: (_) => startCount++,
        onAnimateEnd: (_) => endCount++,
      );

      final result = diff.layout();
      // 同步 onLayout 直接返回 List<AnimNode>，不额外包装 Future
      expect(result, isA<List<AnimNode>>());
      final anims = result as List<AnimNode>;
      expect(anims, hasLength(3));

      // t = 0 首帧推进：触发 onAnimateStart 且每组通知首帧回调
      for (final a in anims) {
        a.advanceFrame(0);
      }
      expect(startCount, 1);
      expect(endCount, 0);
      expect(updateBegin.disposed, isFalse);

      // t = 100ms：add 和 remove 完成（实际时长 100ms），但 update 实际时长 200ms 仍在运行
      for (final a in anims) {
        a.advanceFrame(100000);
      }
      expect(endCount, 0);
      expect(updateBegin.disposed, isFalse);
      // remove 完成后，update 在 100ms 收到的 allNodes 已剔除 removeElem
      expect(frameAllSnapshots.last.$1, DiffType.update);
      expect(frameAllSnapshots.last.$3, ['add', 'update']);

      // t = 200ms：update 完成，此时才触发 onAnimateEnd 并释放暂留的 updateBegin
      for (final a in anims) {
        a.advanceFrame(200000);
      }
      expect(endCount, 1);
      expect(updateBegin.disposed, isTrue);
      expect(updateEnd.disposed, isFalse);
      expect(updateEnd.morphState, isNull);

      addElem.dispose();
      updateElem.dispose();
      removeElem.dispose();
    });

    test('相同 totalDuration 多组同帧完成时，等待最后一组完成 t=1 后才触发 onAnimateEnd', () {
      final ctx = _FakeContext();
      final addElem = _TestElement(ctx, 'add', EmptyShape());
      final updateBegin = _TrackedShape(0, 0, 10, 10);
      final updateEnd = _TrackedShape(20, 0, 30, 10);
      final updateElem = _TestElement(ctx, 'update', updateBegin);
      final recordTransform = _RecordingTransform();
      final events = <String>[];

      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [updateElem],
        newNodeList: [addElem, updateElem],
        onLayout: (_) {
          addElem.shape = _TrackedShape(0, 10, 10, 20);
          updateElem.shape = updateEnd;
        },
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => AnimationSpec(
          enter: const AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 100)),
          exit: null,
          update: AnimData(animation: recordTransform, duration: const Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) => events.add('start'),
        onAnimateEnd: (_) => events.add('end(updateT=${recordTransform.appliedT.last})'),
      );

      final anims = diff.layout() as List<AnimNode>;
      expect(anims, hasLength(2));
      for (final a in anims) {
        a.advanceFrame(0);
      }
      // 先推进 add 到终点，不应提前触发 onAnimateEnd
      anims[0].advanceFrame(100000);
      expect(events, ['start']);
      expect(updateBegin.disposed, isFalse);

      // 再推进 update 到终点，先完成 t=1 再触发 onAnimateEnd，且 t=1 只应用一次
      anims[1].advanceFrame(100000);
      expect(events, ['start', 'end(updateT=1.0)']);
      expect(recordTransform.appliedT.where((t) => t == 1.0), hasLength(1));
      expect(recordTransform.appliedT.where((t) => t == 0.0), hasLength(1));
      expect(updateBegin.disposed, isTrue);

      addElem.dispose();
      updateElem.dispose();
    });

    test('动画中途被 dispose 或 stop 取消时释放暂留图形且不触发 onAnimateEnd', () {
      for (final useStop in [false, true]) {
        final ctx = _FakeContext();
        final beginShape = _TrackedShape(0, 0, 10, 10);
        final endShape = _TrackedShape(30, 0, 40, 10);
        final elem = _TestElement(ctx, 'u', beginShape);
        var ended = false;
        var removedCalled = false;

        final diff = DiffLayout<MarkElement>(
          view: _DummyMarkView(),
          oldNodeList: [elem],
          newNodeList: [elem],
          onLayout: (_) => elem.shape = endShape,
          onAnimateFrameUpdate: (_, _, _, _) {},
          removeDataCall: (_) => removedCalled = true,
          optionFun: (_) => const AnimationSpec(
            enter: null,
            exit: null,
            update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100)),
          ),
          onAnimateStart: (_) {},
          onAnimateEnd: (_) => ended = true,
        );

        final anims = diff.layout() as List<AnimNode>;
        anims.single.advanceFrame(0);
        anims.single.advanceFrame(50000);
        expect(beginShape.disposed, isFalse);

        if (useStop) {
          anims.single.stop();
        } else {
          anims.single.dispose();
        }

        expect(beginShape.disposed, isTrue);
        expect(endShape.disposed, isFalse);
        expect(ended, isFalse);
        expect(removedCalled, isFalse);
        elem.dispose();
      }
    });

    test('构建帧阶段抛异常时释放暂留图形，避免内存泄漏', () {
      final ctx = _FakeContext();
      final beginShape = _TrackedShape(0, 0, 10, 10);
      final endShape = _TrackedShape(20, 0, 30, 10);
      final elem = _TestElement(ctx, 'err', beginShape);

      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [elem],
        newNodeList: [elem],
        onLayout: (_) => elem.shape = endShape,
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: _ThrowingTransform(), duration: Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) {},
        onAnimateEnd: (_) {},
      );

      expect(() => diff.layout(), throwsStateError);
      expect(beginShape.disposed, isTrue);
      expect(endShape.disposed, isFalse);
      elem.dispose();
    });

    test('无退场动画时 activeNodes 与帧回调全集不包含无动画移除节点', () {
      final ctx = _FakeContext();
      final addElem = _TestElement(ctx, 'add', EmptyShape());
      final removeElem = _TestElement(ctx, 'remove', _TrackedShape(0, 0, 10, 10));
      List<String>? seenAll;

      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [removeElem],
        newNodeList: [addElem],
        onLayout: (_) => addElem.shape = _TrackedShape(10, 10, 20, 20),
        onAnimateFrameUpdate: (_, _, _, allNodes) => seenAll = [for (final n in allNodes) n.id],
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 100)),
          exit: null,
          update: null,
        ),
        onAnimateStart: (_) {},
        onAnimateEnd: (_) {},
      );

      final anims = diff.layout() as List<AnimNode>;
      expect(diff.activeNodes.map((e) => e.id), ['add']);
      anims.single.advanceFrame(0);
      expect(seenAll, ['add']);
      anims.single.advanceFrame(100000);

      addElem.dispose();
      removeElem.dispose();
    });

    test('无动画路径跳过 onAnimateStart 且不暂留旧图形（含 NoAnimation / 0 时长 / 相同图形 Morph）', () {
      final specs = <AnimationSpec?>[
        null,
        const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 200)),
        ),
        const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration.zero),
        ),
      ];

      for (final spec in specs) {
        final ctx = _FakeContext();
        final beginShape = _TrackedShape(0, 0, 10, 10);
        final endShape = _TrackedShape(30, 0, 40, 10);
        final elem = _TestElement(ctx, 'same', beginShape);
        var started = false;
        var ended = false;
        var disposedDuringLayout = false;

        final diff = DiffLayout<MarkElement>(
          view: _DummyMarkView(),
          oldNodeList: [elem],
          newNodeList: [elem],
          onLayout: (_) {
            elem.shape = endShape;
            // 未发生暂留时，替换 shape 应立即释放旧图形
            disposedDuringLayout = beginShape.disposed;
          },
          onAnimateFrameUpdate: (_, _, _, _) {},
          removeDataCall: (_) {},
          optionFun: (_) => spec,
          onAnimateStart: (_) => started = true,
          onAnimateEnd: (_) => ended = true,
        );

        final anims = diff.layout() as List<AnimNode>;
        expect(anims, isEmpty);
        expect(disposedDuringLayout, isTrue);
        expect(started, isFalse);
        expect(ended, isTrue);
        elem.dispose();
      }

      // 相同 Shape 且相同 Style 的 MorphAnimation 直接跳过动画并释放暂留
      final ctx = _FakeContext();
      final sharedShape = _TrackedShape(0, 0, 10, 10);
      final elem = _TestElement(ctx, 'unchanged', sharedShape);
      var started = false;
      var ended = false;
      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [elem],
        newNodeList: [elem],
        onLayout: (_) {},
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) => started = true,
        onAnimateEnd: (_) => ended = true,
      );
      expect(diff.layout(), isEmpty);
      expect(started, isFalse);
      expect(ended, isTrue);
      expect(sharedShape.disposed, isFalse);
      elem.dispose();
    });
  });

  group('DiffShapes 正确性与性能回归', () {
    test('startValueFun/endValueFun 每项仅按准确 DiffType 调用一次，且 t=0 与 t=1 不重复应用', () {
      final startCalls = <(String, DiffType)>[];
      final endCalls = <(String, DiffType)>[];
      final applied = <(String, double)>[];

      final oldA = _BoxItem('a', 0);
      final oldB = _BoxItem('b', 10);
      final newA = _BoxItem('a', 20);
      final newC = _BoxItem('c', 30);

      final diff = DiffShapes<_BoxItem, String, double>(
        oldDataFun: () => [oldA, oldB],
        newDataFun: () => [newA, newC],
        keyFun: (s) => s.id,
        startValueFun: (s, type) {
          startCalls.add((s.id, type));
          return type == DiffType.add ? 0 : s.value;
        },
        endValueFun: (s, type) {
          endCalls.add((s.id, type));
          return type == DiffType.remove ? 0 : s.value;
        },
        applyFun: (s, begin, end, t) {
          s.value = begin + (end - begin) * t;
          applied.add((s.id, t));
        },
        animation: const AnimationSpec(
          enter: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100)),
          update: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100)),
          exit: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100)),
        ),
        onOnceFrameUpdate: (_, _, _, _) {},
        onAnimateStart: (_) {},
        onAnimateEnd: (_) {},
      );

      final nodes = diff.layout(false);
      expect(nodes, hasLength(3));
      expect(startCalls, unorderedEquals([('c', DiffType.add), ('a', DiffType.update), ('b', DiffType.remove)]));
      expect(endCalls, unorderedEquals([('c', DiffType.add), ('a', DiffType.update), ('b', DiffType.remove)]));
      // 初始化阶段每项只应用一次 t = 0
      expect(applied.where((e) => e.$2 == 0.0), hasLength(3));

      for (final n in nodes) {
        n.advanceFrame(0);
      }
      // 首帧 t=0 不重复 applyFun
      expect(applied.where((e) => e.$2 == 0.0), hasLength(3));

      for (final n in nodes) {
        n.advanceFrame(100000);
      }
      // 完成阶段每项只应用一次 t = 1
      expect(applied.where((e) => e.$2 == 1.0), hasLength(3));
      expect(newA.value, 20);
      expect(newC.value, 30);
      expect(oldB.value, 0);
    });

    test('不同 speed 与中途 stop/dispose 行为正确：正常等最慢组结束，中断保留中间态不触发结束', () {
      final oldA = _BoxItem('a', 0);
      final oldB = _BoxItem('b', 100);
      final newA = _BoxItem('a', 100);
      final newC = _BoxItem('c', 100);

      var ended = false;
      List<String>? lastUpdateAll;
      final diff = DiffShapes<_BoxItem, String, double>(
        oldDataFun: () => [oldA, oldB],
        newDataFun: () => [newA, newC],
        keyFun: (s) => s.id,
        startValueFun: (s, type) => type == DiffType.add ? 0 : s.value,
        endValueFun: (s, type) => type == DiffType.remove ? 0 : s.value,
        applyFun: (s, begin, end, t) => s.value = begin + (end - begin) * t,
        animation: const AnimationSpec(
          enter: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100), speed: 1.0),
          exit: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100), speed: 1.0),
          update: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100), speed: 0.5),
        ),
        onOnceFrameUpdate: (t, type, _, all) {
          if (type == DiffType.update) {
            lastUpdateAll = [for (final item in all) item.id];
          }
        },
        onAnimateStart: (_) {},
        onAnimateEnd: (_) => ended = true,
      );

      final nodes = diff.layout(false);
      for (final n in nodes) {
        n.advanceFrame(0);
      }
      for (final n in nodes) {
        n.advanceFrame(100000);
      }
      expect(ended, isFalse);
      expect(newA.value, 50);
      expect(lastUpdateAll, ['a', 'c']);

      // 用 stop() 中断仍在运行的 update 节点：保留 50，不跳变到 100，不触发 onAnimateEnd
      nodes.last.stop();
      expect(newA.value, 50);
      expect(ended, isFalse);
    });

    test('V 为 Shape 且使用默认 NoAnimation 时仍执行 applyFun', () {
      final beginShape = _TrackedShape(0, 0, 10, 10);
      final endShape = _TrackedShape(50, 0, 60, 10);
      final appliedProgress = <double>[];

      final diff = DiffShapes<_TrackedShape, String, _TrackedShape>(
        oldDataFun: () => [beginShape],
        newDataFun: () => [endShape],
        keyFun: (_) => 'same',
        startValueFun: (s, _) => s,
        endValueFun: (s, _) => s,
        applyFun: (shape, begin, end, t) => appliedProgress.add(t),
        onOnceFrameUpdate: (_, _, _, _) {},
        onAnimateStart: (_) {},
        onAnimateEnd: (_) {},
      );

      final nodes = diff.layout(false);
      expect(nodes, hasLength(1));
      nodes.single.advanceFrame(0);
      nodes.single.advanceFrame(150000);
      nodes.single.advanceFrame(300000);
      expect(appliedProgress, [0.0, 0.5, 1.0]);
    });

    test('无退场动画时 activeShapes 不含移除项；无动画跳过 onAnimateStart；重复 layout 与非法 animation 抛异常', () {
      expect(
        () => DiffShapes<_BoxItem, String, double>(
          oldDataFun: () => const [],
          newDataFun: () => const [],
          keyFun: (s) => s.id,
          startValueFun: (s, _) => s.value,
          endValueFun: (s, _) => s.value,
          applyFun: (_, _, _, _) {},
          animation: 'invalid',
          onOnceFrameUpdate: (_, _, _, _) {},
          onAnimateStart: (_) {},
          onAnimateEnd: (_) {},
        ),
        throwsArgumentError,
      );

      var startedWithExitNull = false;
      List<String>? startIds;
      final diffExitNull = DiffShapes<_BoxItem, String, double>(
        oldDataFun: () => [_BoxItem('old', 1)],
        newDataFun: () => [_BoxItem('new', 1)],
        keyFun: (s) => s.id,
        startValueFun: (s, type) => type == DiffType.add ? 0 : s.value,
        endValueFun: (s, type) => type == DiffType.remove ? 0 : s.value,
        applyFun: (s, begin, end, t) => s.value = begin + (end - begin) * t,
        animation: const AnimationSpec(
          enter: AnimData(animation: NoAnimation(), duration: Duration(milliseconds: 100)),
          update: null,
          exit: null,
        ),
        onOnceFrameUpdate: (_, _, _, _) {},
        onAnimateStart: (sl) {
          startedWithExitNull = true;
          startIds = [for (final s in sl) s.id];
        },
        onAnimateEnd: (_) {},
      );

      final nodes = diffExitNull.layout(false);
      expect(diffExitNull.activeShapes.map((e) => e.id), ['new']);
      nodes.single.advanceFrame(0);
      expect(startedWithExitNull, isTrue);
      expect(startIds, ['new']);
      expect(() => diffExitNull.layout(false), throwsStateError);

      var noAnimStarted = false;
      var noAnimEnded = false;
      final diffNoAnim = DiffShapes<_BoxItem, String, double>(
        oldDataFun: () => [_BoxItem('a', 1)],
        newDataFun: () => [_BoxItem('a', 2)],
        keyFun: (s) => s.id,
        startValueFun: (s, _) => s.value,
        endValueFun: (s, _) => s.value,
        applyFun: (s, begin, end, t) => s.value = begin + (end - begin) * t,
        animation: null,
        onOnceFrameUpdate: (_, _, _, _) {},
        onAnimateStart: (_) => noAnimStarted = true,
        onAnimateEnd: (_) => noAnimEnded = true,
      );
      expect(diffNoAnim.layout(false), isEmpty);
      expect(noAnimStarted, isFalse);
      expect(noAnimEnded, isTrue);
    });
  });
}

class _FakeContext extends Fake implements Context {}

class _DummyCoordView extends Fake implements CoordView {
  @override
  final Coord coord = Cartesian();
}

class _DummyMarkView extends Fake implements MarkView {
  @override
  CoordView get coord => _DummyCoordView();
}

class _TrackedShape extends RectShape {
  bool disposed = false;
  int disposeCount = 0;

  _TrackedShape(double left, double top, double right, double bottom)
    : super(left: left, top: top, right: right, bottom: bottom);

  @override
  void dispose() {
    disposed = true;
    disposeCount++;
    super.dispose();
  }
}

class _TestElement extends MarkElement {
  @override
  final String id;

  _TestElement(super.context, this.id, Shape initialShape) {
    shape = initialShape;
    style = const PaintStyle.fill(fillColor: Color(0xFFFF0000));
  }

  @override
  Mark get mark => throw UnimplementedError();

  @override
  void applyStateResolver() {}

  @override
  Future<Shape> onSyncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) async => shape;

  @override
  Future<PaintStyle> onSyncStyle() async => style;

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;
}

class _BoxItem {
  final String id;
  double value;

  _BoxItem(this.id, this.value);
}

final class _RecordingTransform extends AnimationTransform<int> {
  final List<double> appliedT = [];

  _RecordingTransform();

  @override
  AnimFrame<int> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) =>
      AnimFrame(spec, a, b, 0, 1, coordTransposed: coordTransposed);

  @override
  void applyAnim(AnimFrame<int> frame, double t) {
    appliedT.add(t);
  }
}

final class _ThrowingTransform extends AnimationTransform<int> {
  const _ThrowingTransform();

  @override
  AnimFrame<int> createAnimaFrame(bool coordTransposed, AnimData spec, Shape a, Shape b) {
    throw StateError('boom');
  }

  @override
  void applyAnim(AnimFrame<int> frame, double t) {}
}
