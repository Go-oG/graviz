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
  late final _debouncer = createDebouncer<Offset>(
    wait: debounceWait,
    leading: debounceLeading,
    trailing: debounceTrailing,
    callback: (request) {
      if (!hasContext) {
        return;
      }
      _handleNow(context, request);
    },
  );

  ElementByInteraction({
    this.multiSelect = false,
    this.autoChangeState = false,
    this.debounceWait = const Duration(milliseconds: 8),
    this.debounceLeading = true,
    this.debounceTrailing = true,
    super.enable,
    required super.events,
  });

  final Map<MarkView, _ElementViewTrack> _tracks = Map<MarkView, _ElementViewTrack>.identity();
  final ViewRevisionCache<Map<Object, List<MarkElement>>> _keyIndexes = ViewRevisionCache();
  static const ElementStateApplier _stateApplier = ElementStateApplier();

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
    _keyIndexes.pruneDisposed();
    return _keyIndexes.getOrBuild(view, (v) {
      final groups = <Object, List<MarkElement>>{};
      for (final element in v.getAllElements()) {
        if (element is! MarkElement || element.removed) {
          continue;
        }
        final key = getKey(element);
        if (key == null) {
          continue;
        }
        groups.putIfAbsent(key, () => <MarkElement>[]).add(element);
      }
      return groups;
    });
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
    final dirtyRect = _stateApplier.applyState(element, (_) => mutate());
    if (dirtyRect != null) {
      dirty.add(dirtyRect);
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

/// 悬停高亮类元素交互的公共基类。
abstract class ElementHighlightBase extends ElementByInteraction {
  ElementHighlightBase({
    super.enable,
    super.multiSelect = false,
    super.debounceWait,
    super.debounceLeading,
    super.debounceTrailing,
  }) : super(events: const [TriggerEvent.hover], autoChangeState: false);

  @override
  void onHoverStart(Context c, GestureEvent event) => handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => handle(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) => clearAll();

  @override
  NodeState get hitState => NodeState.active;

  @override
  NodeState? get notHitState => NodeState.inactive;
}

/// 点击选中类元素交互的公共基类。
abstract class ElementSelectBase extends ElementByInteraction {
  /// 是否允许点击已选中的元素时取消选中
  final bool toggleOnHit;

  ElementSelectBase({
    super.multiSelect,
    super.enable,
    this.toggleOnHit = true,
    super.debounceLeading,
    super.debounceTrailing,
  }) : super(events: const [TriggerEvent.tap], autoChangeState: toggleOnHit, debounceWait: Duration.zero);

  @override
  void onTap(Context c, GestureEvent event) => handle(c, event.position);

  @override
  NodeState get hitState => NodeState.selected;

  @override
  NodeState? get notHitState => NodeState.unselected;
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
