import 'dart:collection';

/// 关键帧之间的元素变化类型
enum KeyframeTransitionType { enter, update, exit, merge, split }

/// 参与关键帧匹配的视觉元素
class KeyframeVisualItem<T> {
  final T value;
  final Object scopeKey;
  final Object key;
  final Object? groupKey;

  const KeyframeVisualItem({required this.value, required this.scopeKey, required this.key, this.groupKey});
}

/// 一组具有相同过渡语义的视觉元素
class KeyframeTransition<T> {
  final KeyframeTransitionType type;
  final List<KeyframeVisualItem<T>> from;
  final List<KeyframeVisualItem<T>> to;

  KeyframeTransition({
    required this.type,
    required Iterable<KeyframeVisualItem<T>> from,
    required Iterable<KeyframeVisualItem<T>> to,
  }) : from = List.unmodifiable(from),
       to = List.unmodifiable(to);

  KeyframeTransition._owned({
    required this.type,
    required List<KeyframeVisualItem<T>> from,
    required List<KeyframeVisualItem<T>> to,
  }) : from = from.isEmpty ? const [] : UnmodifiableListView(from),
       to = to.isEmpty ? const [] : UnmodifiableListView(to);
}

/// 关键帧元素匹配结果
class KeyframeMatchResult<T> {
  final List<KeyframeTransition<T>> transitions;

  KeyframeMatchResult(Iterable<KeyframeTransition<T>> transitions) : transitions = List.unmodifiable(transitions);

  Iterable<KeyframeTransition<T>> ofType(KeyframeTransitionType type) => transitions.where((item) => item.type == type);

  bool get isEmpty => transitions.isEmpty;
}

/// 按照 G2 key/groupKey 语义匹配两帧视觉元素
/// 按目标顺序依次尝试更新、合并和拆分，已消费的源元素不再参与后续匹配
class KeyframeMatcher<T> {
  const KeyframeMatcher();

  KeyframeMatchResult<T> match(Iterable<KeyframeVisualItem<T>> from, Iterable<KeyframeVisualItem<T>> to) {
    final oldItems = from.toList(growable: false);
    final newItems = to.toList(growable: false);
    final oldByKey = <_ScopedKey, KeyframeVisualItem<T>>{};
    final oldByGroup = <_ScopedKey, List<KeyframeVisualItem<T>>>{};

    for (final item in oldItems) {
      final scopedKey = _ScopedKey(item.scopeKey, item.key);
      if (oldByKey.containsKey(scopedKey)) {
        throw StateError('Duplicate key(${item.key}) in scope(${item.scopeKey}) of source frame.');
      }
      oldByKey[scopedKey] = item;
      final groupKey = item.groupKey;
      if (groupKey != null) {
        oldByGroup.putIfAbsent(_ScopedKey(item.scopeKey, groupKey), () => []).add(item);
      }
    }

    final seenNewKeys = <_ScopedKey>{};
    final consumedOld = <KeyframeVisualItem<T>>{};
    final transitions = <KeyframeTransition<T>>[];
    final splitByKey = <_ScopedKey, List<KeyframeVisualItem<T>>>{};

    for (final item in newItems) {
      final scopedKey = _ScopedKey(item.scopeKey, item.key);
      if (!seenNewKeys.add(scopedKey)) {
        throw StateError('Duplicate key(${item.key}) in scope(${item.scopeKey}) of target frame.');
      }

      final sameKey = oldByKey.remove(scopedKey);
      if (sameKey != null && consumedOld.add(sameKey)) {
        transitions.add(KeyframeTransition._owned(type: KeyframeTransitionType.update, from: [sameKey], to: [item]));
        continue;
      }

      final mergeSources = oldByGroup[scopedKey]
          ?.where((source) => !consumedOld.contains(source))
          .toList(growable: false);
      if (mergeSources != null && mergeSources.isNotEmpty) {
        for (final source in mergeSources) {
          consumedOld.add(source);
          oldByKey.remove(_ScopedKey(source.scopeKey, source.key));
        }
        transitions.add(KeyframeTransition._owned(type: KeyframeTransitionType.merge, from: mergeSources, to: [item]));
        continue;
      }

      final groupKey = item.groupKey;
      if (groupKey != null) {
        final splitKey = _ScopedKey(item.scopeKey, groupKey);
        final pendingSplit = splitByKey[splitKey];
        if (pendingSplit != null) {
          pendingSplit.add(item);
          continue;
        }

        final splitSource = oldByKey.remove(splitKey);
        if (splitSource != null && consumedOld.add(splitSource)) {
          final targets = [item];
          splitByKey[splitKey] = targets;
          transitions.add(
            KeyframeTransition._owned(type: KeyframeTransitionType.split, from: [splitSource], to: targets),
          );
          continue;
        }
      }

      transitions.add(KeyframeTransition._owned(type: KeyframeTransitionType.enter, from: const [], to: [item]));
    }

    for (final item in oldItems) {
      if (!consumedOld.contains(item)) {
        transitions.add(KeyframeTransition._owned(type: KeyframeTransitionType.exit, from: [item], to: const []));
      }
    }

    return KeyframeMatchResult(transitions);
  }
}

class _ScopedKey {
  final Object scope;
  final Object key;

  const _ScopedKey(this.scope, this.key);

  @override
  bool operator ==(Object other) => other is _ScopedKey && scope == other.scope && key == other.key;

  @override
  int get hashCode => Object.hash(scope, key);
}
