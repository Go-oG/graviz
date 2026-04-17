import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  const matcher = KeyframeMatcher<String>();

  test('matches update enter exit merge and split in G2 priority order', () {
    final result = matcher.match(
      [
        _item('update-old', 'u'),
        _item('exit', 'x'),
        _item('merge-1', 'm1', groupKey: 'g'),
        _item('merge-2', 'm2', groupKey: 'g'),
        _item('split-source', 's'),
      ],
      [
        _item('update-new', 'u'),
        _item('merge-target', 'g'),
        _item('split-1', 'c1', groupKey: 's'),
        _item('split-2', 'c2', groupKey: 's'),
        _item('enter', 'e'),
      ],
    );

    expect(result.transitions.map((item) => item.type), [
      KeyframeTransitionType.update,
      KeyframeTransitionType.merge,
      KeyframeTransitionType.split,
      KeyframeTransitionType.enter,
      KeyframeTransitionType.exit,
    ]);

    final merge = result.ofType(KeyframeTransitionType.merge).single;
    expect(merge.from.map((item) => item.value), ['merge-1', 'merge-2']);
    expect(merge.to.single.value, 'merge-target');

    final split = result.ofType(KeyframeTransitionType.split).single;
    expect(split.from.single.value, 'split-source');
    expect(split.to.map((item) => item.value), ['split-1', 'split-2']);
  });

  test('keeps equal element keys isolated by layer scope', () {
    final result = matcher.match(
      [_item('a-old', 'same', scope: 'a'), _item('b-old', 'same', scope: 'b')],
      [_item('b-new', 'same', scope: 'b'), _item('a-new', 'same', scope: 'a')],
    );

    final updates = result.ofType(KeyframeTransitionType.update).toList();
    expect(updates, hasLength(2));
    expect(updates[0].from.single.value, 'b-old');
    expect(updates[0].to.single.value, 'b-new');
    expect(updates[1].from.single.value, 'a-old');
    expect(updates[1].to.single.value, 'a-new');
  });

  test('rejects duplicate keys in the same scope', () {
    expect(
      () => matcher.match([_item('a', 'same'), _item('b', 'same')], const []),
      throwsStateError,
    );
    expect(
      () => matcher.match(const [], [_item('a', 'same'), _item('b', 'same')]),
      throwsStateError,
    );
  });

  test('匹配结果的自有列表保持只读且包含全部拆分目标', () {
    final result = matcher.match(
      [_item('source', 's')],
      [
        _item('one', 'a', groupKey: 's'),
        _item('two', 'b', groupKey: 's'),
      ],
    );
    final split = result.transitions.single;
    expect(split.to.map((item) => item.value), ['one', 'two']);
    expect(() => split.to.clear(), throwsUnsupportedError);
    expect(() => split.from.clear(), throwsUnsupportedError);
    expect(() => result.transitions.clear(), throwsUnsupportedError);
  });

  test('公开过渡构造函数继续复制调用方集合', () {
    final source = [_item('a', 'a')];
    final target = [_item('b', 'b')];
    final transition = KeyframeTransition(type: KeyframeTransitionType.update, from: source, to: target);
    source.clear();
    target.clear();
    expect(transition.from, hasLength(1));
    expect(transition.to, hasLength(1));
  });
}

KeyframeVisualItem<String> _item(
  String value,
  String key, {
  String scope = 'layer',
  String? groupKey,
}) {
  return KeyframeVisualItem(
    value: value,
    scopeKey: scope,
    key: key,
    groupKey: groupKey,
  );
}
