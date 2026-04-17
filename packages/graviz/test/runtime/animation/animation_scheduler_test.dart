import 'package:flutter/rendering.dart' show RenderBox;
import 'package:flutter/scheduler.dart' as scheduler;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  testWidgets('全部节点挂起时停止 Ticker，恢复后保持节点和时钟连续', (tester) async {
    final provider = _TickerProvider();
    final host = _Host(provider);
    final node = _Node('clock');
    host.addAnimation(node);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final calls = node.deltas.length;
    final time = host.nowMicros;
    host.suspendAnimation(node);
    expect(host.hasActiveNodes, isTrue);
    expect(host.hasRunnableNodes, false);
    final ticks = provider.ticks;
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(provider.ticks, ticks);
    expect(node.deltas, hasLength(calls));
    expect(node.disposed, false);
    host.resumeAnimation(node);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(node.deltas.length, greaterThan(calls));
    expect(node.deltas.every((delta) => delta >= 0), isTrue);
    expect(host.nowMicros, greaterThanOrEqualTo(time));
    expect(host.added, 1);
    expect(provider.created, 2);
    host.removeAnimation(node);
    expect(node.disposed, isTrue);
    host.dispose();
  });

  testWidgets('挂起一个节点不影响其他节点且按键清理包含挂起节点', (tester) async {
    final host = _Host(_TickerProvider());
    final a = _Node('a');
    final b = _Node('b');
    host.addAnimations([a, b]);
    await tester.pump();
    final aCalls = a.deltas.length;
    final bCalls = b.deltas.length;
    host.suspendAnimation(a);
    await tester.pump(const Duration(milliseconds: 20));
    expect(a.deltas.length, aCalls);
    expect(b.deltas.length, greaterThan(bCalls));
    expect(host.hasRunnableNodes, isTrue);
    host.disposeAnimations(['a']);
    expect(a.disposed, isTrue);
    host.suspendAnimation(b);
    expect(host.hasRunnableNodes, false);
    host.clearAnimation();
    expect(host.hasActiveNodes, false);
    expect(b.disposed, isTrue);
    host.dispose();
  });

  testWidgets('首帧前和 tick 内都可以挂起节点', (tester) async {
    final provider = _TickerProvider();
    final host = _Host(provider);
    late _Node node;
    node = _Node('clock', onFrame: () => host.suspendAnimation(node));
    host.addAnimation(node);
    host.suspendAnimation(node);
    await tester.pump();
    expect(provider.ticks, 0);
    host.resumeAnimation(node);
    await tester.pump();
    expect(node.deltas, hasLength(1));
    expect(host.hasRunnableNodes, false);
    final ticks = provider.ticks;
    await tester.pump(const Duration(seconds: 1));
    expect(provider.ticks, ticks);
    host.dispose();
  });
}

class _TickerProvider implements scheduler.TickerProvider {
  int created = 0;
  int ticks = 0;

  @override
  scheduler.Ticker createTicker(scheduler.TickerCallback onTick) {
    created++;
    return scheduler.Ticker((duration) {
      ticks++;
      onTick(duration);
    });
  }
}

class _Host extends RenderBox with AnimSchedulerHostMixin {
  final _TickerProvider provider;
  int added = 0;

  _Host(this.provider);

  @override
  scheduler.TickerProvider getTickerProvider() => provider;

  @override
  void onShouldCallRepaint() {}

  @override
  void onAnimNodeAdded(AnimNode animation) => added++;
}

class _Node extends BaseAnimNode {
  final List<int> deltas = [];
  final void Function()? onTick;
  bool disposed = false;

  _Node(String key, {void Function()? onFrame}) : onTick = onFrame, super(key: key);

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    deltas.add(deltaMicros);
    onTick?.call();
    return AnimFrameResult.continueTick;
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
