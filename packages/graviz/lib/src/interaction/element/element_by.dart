import 'dart:collection';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class ElementByInteraction extends Interaction {
  final bool multiSelect;

  // 是否允许自动更改状态
  // 通常 Hover 应为 false（悬停不切换）
  // Select 应为 true（再次点击取消选中）
  final bool autoChangeState;
  final Duration debounceWait;
  final bool debounceLeading;
  final bool debounceTrailing;
  late final Debouncer<Offset> _debouncer;

  ElementByInteraction({
    this.multiSelect = false,
    this.autoChangeState = false,
    this.debounceWait = const Duration(milliseconds: 8),
    this.debounceLeading = true,
    this.debounceTrailing = true,
    super.enable,
    required super.events,
  }) {
    _debouncer = Debouncer(
      wait: debounceWait,
      leading: debounceLeading,
      trailing: debounceTrailing,
      callback: (request) {
        if (isDisposed || !enable || !hasContext) {
          return;
        }
        _handleNow(context, request);
      },
    );
  }

  final Map<MarkView, _ElementViewTrack> _tracks = Map<MarkView, _ElementViewTrack>.identity();
  final Map<MarkView, _KeyIndexCache> _keyIndexes = Map<MarkView, _KeyIndexCache>.identity();

  /// 若 key 为元素自身（如 [ElementHighlight] / [ElementSelect]），可跳过分组索引构建
  @protected
  bool get isSingleElementKey => false;

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      clearAll();
    }
  }

  @override
  void onDetach(Context context) {
    _debouncer.cancel();
    _clearTrackedViews(skipDetached: true);
    _tracks.clear();
    _keyIndexes.clear();
    super.onDetach(context);
  }

  @protected
  void handle(Context c, Offset globalPos) {
    if (isDisposed || !enable) {
      return;
    }
    if (debounceWait <= Duration.zero) {
      _handleNow(c, globalPos);
      return;
    }
    _debouncer.call(globalPos);
  }

  void _handleNow(Context c, Offset globalPos) {
    if (isDisposed || !enable) {
      return;
    }
    final hitViews = searchMarkViews(c, globalPos);
    MarkView? hitView;
    MarkElement? hitElement;
    Object? targetObj;

    // 视图列表后绘制的在最顶层，hitTestElements 内部已按 drawOrder 从高到低排序
    for (var i = hitViews.length - 1; i >= 0; i--) {
      final view = hitViews[i];
      final local = view.globalToLocal(globalPos, includeScroll: true);
      final rawElements = view.hitTestElements(local);
      for (var j = 0; j < rawElements.length; j++) {
        final candidate = rawElements[j];
        if (candidate is! MarkElement || candidate.removed) {
          continue;
        }
        final key = getKey(candidate);
        if (key != null) {
          hitView = view;
          hitElement = candidate;
          targetObj = key;
          break;
        }
      }
      if (hitElement != null) {
        break;
      }
    }

    if (hitView == null || hitElement == null || targetObj == null) {
      _clearTrackedViews();
      return;
    }

    final scopeViews = _scopeViewsOf(hitView);
    if (!multiSelect) {
      final scopeSet = Set<MarkView>.identity()..addAll(scopeViews);
      _clearTrackedViews(except: scopeSet);
    }

    if (!autoChangeState && !multiSelect && _canSkipScopeUpdate(scopeViews, targetObj)) {
      return;
    }

    final matchedByView = Map<MarkView, List<MarkElement>>.identity();
    for (final view in scopeViews) {
      matchedByView[view] = _matchedElements(view, hitView, hitElement, targetObj);
    }

    final isTogglingOff = autoChangeState && _isGroupSelected(matchedByView, hitElement);
    if (isTogglingOff) {
      _applyToggleOff(scopeViews, matchedByView);
      return;
    }

    _applyActivate(scopeViews, matchedByView, targetObj);
  }
  List<MarkView> _scopeViewsOf(MarkView hitView) {
    final parent = hitView.parent;
    if (parent is CoordView) {
      final list = markViewsOfCoord(parent).toList(growable: false);
      if (list.isNotEmpty) {
        return list;
      }
    }
    return <MarkView>[hitView];
  }

  bool _canSkipScopeUpdate(List<MarkView> scopeViews, Object targetObj) {
    final hasNotState = notHitState != null;
    for (final view in scopeViews) {
      final track = _tracks[view];
      if (track == null ||
          track.storeRevision != view.elementStore.revision ||
          track.lastSingleTarget != targetObj ||
          (hasNotState && !track.hasInactiveApplied)) {
        return false;
      }
    }
    return true;
  }

  List<MarkElement> _matchedElements(MarkView view, MarkView hitView, MarkElement hitElement, Object targetObj) {
    if (isSingleElementKey) {
      return identical(view, hitView) ? <MarkElement>[hitElement] : const <MarkElement>[];
    }
    final index = _resolveKeyIndex(view);
    return index[targetObj] ?? const <MarkElement>[];
  }

  Map<Object, List<MarkElement>> _resolveKeyIndex(MarkView view) {
    final revision = view.elementStore.revision;
    final cached = _keyIndexes[view];
    if (cached != null && cached.storeRevision == revision) {
      return cached.groups;
    }
    final groups = <Object, List<MarkElement>>{};
    for (final element in view.getAllElements()) {
      if (element is! MarkElement || element.removed) {
        continue;
      }
      final key = getKey(element);
      if (key == null) {
        continue;
      }
      groups.putIfAbsent(key, () => <MarkElement>[]).add(element);
    }
    _keyIndexes[view] = _KeyIndexCache(storeRevision: revision, groups: groups);
    // 清理已销毁的视图缓存，避免内存泄漏
    if (_keyIndexes.length > 8) {
      _keyIndexes.removeWhere((v, _) => v.isDisposed);
    }
    return groups;
  }

  bool _isGroupSelected(Map<MarkView, List<MarkElement>> matchedByView, MarkElement hitElement) {
    if (hitElement.containsState(hitState)) {
      return true;
    }
    for (final list in matchedByView.values) {
      for (final e in list) {
        if (e.containsState(hitState)) {
          return true;
        }
      }
    }
    return false;
  }

  void _applyToggleOff(List<MarkView> scopeViews, Map<MarkView, List<MarkElement>> matchedByView) {
    if (!multiSelect) {
      for (final view in scopeViews) {
        _clearView(view);
      }
      return;
    }

    var anyRemainingActive = false;
    for (final view in scopeViews) {
      final track = _tracks[view];
      if (track == null) {
        continue;
      }
      final matched = matchedByView[view] ?? const <MarkElement>[];
      for (final e in matched) {
        track.activeElements.remove(e);
      }
      track.lastSingleTarget = null;
      if (track.activeElements.isNotEmpty) {
        anyRemainingActive = true;
      }
    }

    if (!anyRemainingActive) {
      for (final view in scopeViews) {
        _clearView(view);
      }
      return;
    }

    final notState = notHitState;
    for (final view in scopeViews) {
      final matched = matchedByView[view];
      if (matched == null || matched.isEmpty) {
        continue;
      }
      final dirty = <Rect>[];
      for (final e in matched) {
        if (notState == null) {
          _applyElementChange(e, () => e.removeState(hitState), dirty);
        } else {
          _applyElementChange(e, () => e.addAndRemoveState(notState, hitState), dirty);
        }
      }
      repaintDirty(view, dirty);
    }
  }

  void _applyActivate(
    List<MarkView> scopeViews,
    Map<MarkView, List<MarkElement>> matchedByView,
    Object targetObj,
  ) {
    final notState = notHitState;
    final canCacheSingle = !autoChangeState && !multiSelect;

    for (final view in scopeViews) {
      final revision = view.elementStore.revision;
      final matched = matchedByView[view] ?? const <MarkElement>[];
      final track = _tracks[view];
      final dirty = <Rect>[];

      final canIncremental =
          track != null && track.storeRevision == revision && (notState == null || track.hasInactiveApplied);

      if (canIncremental) {
        if (multiSelect) {
          for (final e in matched) {
            if (track.activeElements.add(e)) {
              _setHitState(e, notState, dirty);
            }
          }
        } else {
          final nextActive = HashSet<MarkElement>.identity()..addAll(matched);
          for (final prev in track.activeElements) {
            if (!nextActive.contains(prev)) {
              _setNonHitState(prev, notState, dirty);
            }
          }
          for (final e in matched) {
            if (!track.activeElements.contains(e)) {
              _setHitState(e, notState, dirty);
            }
          }
          track.activeElements = nextActive;
        }
        track.lastSingleTarget = canCacheSingle ? targetObj : null;
        repaintDirty(view, dirty);
        continue;
      }

      // 首次进入或 elementStore revision 变更时，执行一次全量对齐并建立增量基线
      final nextActive = HashSet<MarkElement>.identity();
      if (multiSelect && track != null) {
        for (final prev in track.activeElements) {
          if (!prev.removed && prev.containsState(hitState)) {
            nextActive.add(prev);
          }
        }
      }
      nextActive.addAll(matched);

      for (final element in view.getAllElements()) {
        if (element is! MarkElement || element.removed) {
          continue;
        }
        if (nextActive.contains(element)) {
          _setHitState(element, notState, dirty);
        } else {
          _setNonHitState(element, notState, dirty);
        }
      }

      _tracks[view] = _ElementViewTrack(
        storeRevision: revision,
        activeElements: nextActive,
        hasInactiveApplied: notState != null,
        lastSingleTarget: canCacheSingle ? targetObj : null,
      );
      repaintDirty(view, dirty);
    }
  }
  void clear(MarkView view) {
    _debouncer.cancel();
    _clearView(view);
  }

  void _clearView(MarkView view, {bool skipDetached = false}) {
    final track = _tracks.remove(view);
    if (track == null) {
      return;
    }
    if (skipDetached && (view.parent == null || view.isDisposed)) {
      return;
    }

    final dirty = <Rect>[];
    final states = _interactionStates();
    final cleared = HashSet<MarkElement>.identity();

    if (track.hasInactiveApplied && !view.isDisposed) {
      for (final element in view.getAllElements()) {
        if (element is MarkElement) {
          cleared.add(element);
          _removeStates(element, states, dirty);
        }
      }
    }
    for (final element in track.activeElements) {
      if (cleared.add(element)) {
        _removeStates(element, states, dirty);
      }
    }

    if (view.parent != null && !view.isDisposed) {
      repaintDirty(view, dirty);
    }
  }

  @protected
  void clearAll() {
    _debouncer.cancel();
    _clearTrackedViews();
  }

  void _clearTrackedViews({Set<MarkView> except = const {}, bool skipDetached = false}) {
    if (_tracks.isEmpty) {
      return;
    }
    final staleViews = _tracks.keys.where((view) => !except.contains(view)).toList(growable: false);
    for (final view in staleViews) {
      _clearView(view, skipDetached: skipDetached);
    }
  }

  void _setHitState(MarkElement element, NodeState? notState, List<Rect> dirty) {
    _applyElementChange(
      element,
      () => notState == null ? element.addState(hitState) : element.addAndRemoveState(hitState, notState),
      dirty,
    );
  }

  void _setNonHitState(MarkElement element, NodeState? notState, List<Rect> dirty) {
    _applyElementChange(
      element,
      () {
        if (notState == null) {
          return element.removeState(hitState);
        }
        return element.addAndRemoveState(notState, hitState);
      },
      dirty,
    );
  }

  void _removeStates(MarkElement element, List<NodeState> states, List<Rect> dirty) {
    _applyElementChange(element, () => element.removeStates(states), dirty);
  }

  void _applyElementChange(MarkElement element, bool Function() mutate, List<Rect> dirty) {
    final hasShape = element.shape is! EmptyShape;
    final oldBounds = hasShape ? element.paintBounds : null;
    if (!mutate()) {
      return;
    }
    if (oldBounds != null) {
      final nextBounds = element.shape is! EmptyShape ? element.paintBounds : oldBounds;
      dirty.add(oldBounds.expandToInclude(nextBounds));
    }
  }

  List<NodeState> _interactionStates() {
    final notState = notHitState;
    if (notState == null) {
      return <NodeState>[hitState];
    }
    return <NodeState>[hitState, notState];
  }

  Object? getKey(MarkElement element);

  NodeState get hitState;

  NodeState? get notHitState;
}

final class _ElementViewTrack {
  final int storeRevision;
  Set<MarkElement> activeElements;
  final bool hasInactiveApplied;
  Object? lastSingleTarget;

  _ElementViewTrack({
    required this.storeRevision,
    required this.activeElements,
    required this.hasInactiveApplied,
    required this.lastSingleTarget,
  });
}

final class _KeyIndexCache {
  final int storeRevision;
  final Map<Object, List<MarkElement>> groups;

  const _KeyIndexCache({required this.storeRevision, required this.groups});
}
