import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

typedef _RuntimeType = LayoutRuntime<Object, Object, Object, LayoutAttr, LayoutAttr>;

class _Runtime extends Fake implements _RuntimeType {}

class _View extends Fake implements CoreMarkView {}

class _CountingLayout extends IterativeMarkLayout<int, Object, Object, Object, _RuntimeType> {
  int ticks = 0;

  _CountingLayout({super.fpsRatio = 0}) : super(maxIterations: 1000, maxFrameBudget: Duration.zero);

  @override
  _RuntimeType invert(Context context, Mark mark, Object data, List<LeafElement> nodeList, _RuntimeType? oldDR) =>
      throw UnimplementedError();

  @override
  int onBuildTickData(CoreMarkView view, _RuntimeType dr) => 0;

  @override
  HandleResult onTickLayout(CoreMarkView view, _RuntimeType dr, int tickIndex, double deltaTime, int tickData) {
    ticks++;
    return HandleResult.continuance;
  }
}

class _FailingLayout extends _CountingLayout {
  final bool intercept;

  _FailingLayout(this.intercept);

  @override
  bool onInterceptTick(CoreMarkView view, _RuntimeType dr, LayoutCallback refresher) => intercept;

  @override
  HandleResult onTickLayout(CoreMarkView view, _RuntimeType dr, int tickIndex, double deltaTime, int tickData) {
    throw StateError('tick failed');
  }
}

void main() {
  for (final intercept in [false, true]) {
    testWidgets('迭代布局失败仅报告错误并清理运行状态，拦截模式 $intercept', (tester) async {
      final layout = _FailingLayout(intercept);
      final errors = <Object>[];
      var ends = 0;
      layout.doLayout(
        _View(),
        _Runtime(),
        LayoutCallback(
          onRebuildNodesShape: () => Future<void>.error(StateError('rebuild failed')),
          onUpdateNodesShapePosition: () {},
          onRepaint: () {},
          onLayoutEnd: () => ends++,
          onLayoutError: (error, _) => errors.add(error),
        ),
      );
      await tester.pump();
      expect(errors.single, isA<StateError>());
      expect(ends, 0);
      expect(layout.isLayoutRunning, false);
      expect(tester.binding.transientCallbackCount, 0);
      layout.dispose();
    });
  }

  for (final (interval, fps) in [(16667, 0.0), (8333, 0.0), (16667, 60.0)]) {
    testWidgets('显示帧间隔 $interval µs 限频 $fps 时每帧推进一次且停止后取消调度', (tester) async {
      final layout = _CountingLayout(fpsRatio: fps);
      var publications = 0;
      var ends = 0;
      final phases = <SchedulerPhase>[];
      layout.doLayout(
        _View(),
        _Runtime(),
        LayoutCallback(
          onRebuildNodesShape: () => publications++,
          onUpdateNodesShapePosition: () {
            publications++;
            phases.add(tester.binding.schedulerPhase);
          },
          onRepaint: () {},
          onLayoutEnd: () => ends++,
        ),
      );
      await tester.pump();
      for (var frame = 0; frame < 12; frame++) {
        final before = layout.ticks;
        await tester.pump(Duration(microseconds: interval));
        expect(layout.ticks, before + 1, reason: '第 $frame 帧应有新的模拟结果');
        expect(publications, layout.ticks);
        expect(phases.last, SchedulerPhase.midFrameMicrotasks);
      }
      layout.stopLayout();
      expect(tester.binding.transientCallbackCount, 0);
      final stopped = layout.ticks;
      await tester.pump(const Duration(milliseconds: 50));
      expect(layout.ticks, stopped);
      expect(ends, 0);
      layout.dispose();
    });
  }

  testWidgets('120Hz 显示帧中限频 60Hz 时保持均匀更新', (tester) async {
    final layout = _CountingLayout(fpsRatio: 60);
    layout.doLayout(
      _View(),
      _Runtime(),
      LayoutCallback(
        onRebuildNodesShape: () {},
        onUpdateNodesShapePosition: () {},
        onRepaint: () {},
        onLayoutEnd: () {},
      ),
    );
    await tester.pump();
    final start = layout.ticks;
    for (var pair = 0; pair < 60; pair++) {
      final before = layout.ticks;
      await tester.pump(const Duration(microseconds: 8333));
      await tester.pump(const Duration(microseconds: 8334));
      expect(layout.ticks, before + 1);
    }
    expect(layout.ticks - start, 60);
    layout.dispose();
    await tester.pump();
  });
}
