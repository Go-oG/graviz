import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('normal direction connects repeated iterations', () {
    const timeline = KeyframeTimeline(frameCount: 3, iterationCount: 2);

    expect(_pairs(timeline), ['0-1', '1-2', '2-0', '0-1', '1-2']);
  });

  test('reverse direction starts from the last frame', () {
    const timeline = KeyframeTimeline(
      frameCount: 3,
      direction: KeyframeDirection.reverse,
    );

    expect(timeline.initialFrame, 2);
    expect(_pairs(timeline), ['2-1', '1-0']);
  });

  test('alternate direction skips the repeated boundary frame', () {
    const timeline = KeyframeTimeline(
      frameCount: 3,
      direction: KeyframeDirection.alternate,
      iterationCount: 2,
    );

    expect(_pairs(timeline), ['0-1', '1-2', '2-1', '1-0']);
  });

  test(
    'reverse alternate direction starts in reverse and changes direction',
    () {
      const timeline = KeyframeTimeline(
        frameCount: 3,
        direction: KeyframeDirection.reverseAlternate,
        iterationCount: 2,
      );

      expect(_pairs(timeline), ['2-1', '1-0', '0-1', '1-2']);
    },
  );

  test('single frame and zero iterations do not create transitions', () {
    expect(const KeyframeTimeline(frameCount: 1).steps(), isEmpty);
    expect(
      const KeyframeTimeline(frameCount: 3, iterationCount: 0).steps(),
      isEmpty,
    );
  });

  test('直接定位循环连接段并保留迭代序号', () {
    const timeline = KeyframeTimeline(frameCount: 3, iterationCount: 2);
    expect(timeline.stepCount, 5);
    final bridge = timeline.stepAt(2);
    expect((bridge.from, bridge.to, bridge.iteration), (2, 0, 1));
    final last = timeline.stepAt(4);
    expect((last.from, last.to, last.iteration), (1, 2, 1));
  });

  test('往返时间轴不增加重复边界段', () {
    const timeline = KeyframeTimeline(frameCount: 3, direction: KeyframeDirection.alternate, iterationCount: 2);
    expect(timeline.stepCount, 4);
    final boundary = timeline.stepAt(2);
    expect((boundary.from, boundary.to, boundary.iteration), (2, 1, 1));
  });

  test('无限时间轴可以直接定位很远的段', () {
    const normal = KeyframeTimeline(frameCount: 3, iterationCount: null);
    expect(normal.stepCount, isNull);
    final forward = normal.stepAt(1000000000);
    expect((forward.from, forward.to, forward.iteration), (1, 2, 333333333));
    const alternate = KeyframeTimeline(
      frameCount: 3,
      direction: KeyframeDirection.reverseAlternate,
      iterationCount: null,
    );
    final backward = alternate.stepAt(1000000000);
    expect((backward.from, backward.to, backward.iteration), (2, 1, 500000000));
  });

  test('空时间轴和越界段不会产生有效过渡', () {
    const empty = KeyframeTimeline(frameCount: 3, iterationCount: 0);
    const single = KeyframeTimeline(frameCount: 1, iterationCount: null);
    const finite = KeyframeTimeline(frameCount: 3);
    expect(empty.stepCount, 0);
    expect(single.stepCount, 0);
    expect(single.steps(), isEmpty);
    expect(() => empty.stepAt(0), throwsRangeError);
    expect(() => single.stepAt(0), throwsRangeError);
    expect(() => finite.stepAt(-1), throwsRangeError);
    expect(() => finite.stepAt(2), throwsRangeError);
  });
}

List<String> _pairs(KeyframeTimeline timeline) {
  return timeline.steps().map((step) => '${step.from}-${step.to}').toList();
}
