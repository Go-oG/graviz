import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('提交与帧共享只读快照，后续提交和静默修改不影响旧快照', () async {
    final source = constData<int>([1, 2]);
    addTearDown(source.dispose);
    await source.init();
    final original = source.rowSnapshot;
    final commits = source.commits.take(2).toList();
    source.batch(() => source.setAt(0, 3));
    final replaced = source.rowSnapshot;
    source.batch(() => source.insert(1, 4));
    final inserted = source.rowSnapshot;
    source.mute(() => source.setAt(0, 5));

    final events = await commits;
    expect(events.first.snapshot, same(replaced));
    expect(events.last.snapshot, same(inserted));
    expect(original, [1, 2]);
    expect(replaced, [3, 2]);
    expect(inserted, [3, 4, 2]);
    expect(source.rowSnapshot, [5, 4, 2]);
    expect(() => inserted[0] = 9, throwsUnsupportedError);
  });

  test('派生数据源补齐初始化期间的提交，刷新时继续应用 transform', () async {
    final source = constData<int>([1, 2]);
    final started = Completer<void>();
    final gate = Completer<void>();
    final derived = TransformDataProvider<int, int>(
      source: source,
      converter: (rows) async {
        if (!started.isCompleted) {
          started.complete();
          await gate.future;
          expect(rows, [1, 2]);
        }
        return rows;
      },
      transform: [FilterTransform((value) => value.isEven)],
    );
    addTearDown(source.dispose);
    addTearDown(derived.dispose);

    final init = derived.init();
    await started.future;
    source.batch(() => source.addAll([3, 4]));
    gate.complete();
    await init;
    expect(derived.value, [2, 4]);

    final next = derived.commits.first;
    source.batch(() => source.addAll([5, 6]), label: 'next');
    final commit = await next;
    expect(commit.label, 'next');
    expect(commit.snapshot, [2, 4, 6]);
  });

  test('较慢的旧转换不能覆盖较新的结果', () async {
    final source = constData<int>([1]);
    final started = Completer<void>();
    final gate = Completer<List<int>>();
    final derived = TransformDataProvider<int, int>(
      source: source,
      converter: (rows) {
        if (rows.length != 2) return rows;
        started.complete();
        return gate.future;
      },
    );
    addTearDown(source.dispose);
    addTearDown(derived.dispose);
    final manager = DataProviderManager(onCommit: (_) {}, onError: (_, error, _) => throw error);
    addTearDown(manager.dispose);
    await manager.sync([PointMark<int>(encoders: const [], dataProvider: derived)]);
    source.add(2);
    await started.future;
    final flushed = manager.waitForCommits();
    await Future<void>.value();
    final next = derived.commits.first;
    source.add(3);
    expect((await next).snapshot, [1, 2, 3]);
    await flushed;
    gate.complete([1, 2]);
    await Future<void>.delayed(Duration.zero);
    expect(derived.value, [1, 2, 3]);
  });

  test('取消订阅可结束等待，无需等派生数据转换完成', () async {
    final source = constData<int>([1]);
    final started = Completer<void>();
    final gate = Completer<List<int>>();
    final derived = TransformDataProvider<int, int>(
      source: source,
      converter: (rows) {
        if (rows.length == 1) return rows;
        started.complete();
        return gate.future;
      },
    );
    final manager = DataProviderManager(onCommit: (_) {}, onError: (_, error, _) => throw error);
    addTearDown(source.dispose);
    addTearDown(derived.dispose);
    addTearDown(manager.dispose);
    await manager.sync([PointMark<int>(encoders: const [], dataProvider: derived)]);
    source.add(2);
    await started.future;
    final flushed = manager.waitForCommits();
    await Future<void>.value();
    await manager.sync([]);
    await flushed;
    gate.complete([1, 2]);
  });

  test('切换数据源失败保留原有订阅，随后可重试', () async {
    final first = constData<int>([1]);
    var fail = true;
    final second = TransformDataProvider<int, int>(
      source: first,
      converter: (rows) {
        if (fail) throw StateError('unavailable');
        return rows;
      },
    );
    final events = <DataCommit>[];
    final manager = DataProviderManager(onCommit: events.add, onError: (_, error, _) => throw error);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(manager.dispose);
    final mark = PointMark<int>(encoders: const [], dataProvider: first);
    final next = PointMark<int>(encoders: const [], dataProvider: second);
    await manager.sync([mark]);
    await expectLater(Future<void>.sync(() => manager.sync([next])), throwsStateError);
    first.batch(() => first.add(2));
    await manager.waitForCommits();
    expect(events.single.bucket, same(first));
    expect(manager.marksOf(first), [mark]);
    fail = false;
    await manager.sync([next]);
    expect(manager.marksOf(first), isNull);
    expect(second.value, [1, 2]);
  });
}
