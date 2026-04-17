import 'dart:async';
import 'dart:ui';

import 'package:flutter/animation.dart' as animation;
import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

/// 管理多个完整关键帧子树及其过渡绘制
class TimingKeyframeView extends ViewGroupNode {
  static final Paint _alphaPaint = Paint();
  static const Color _alphaColor = Color(0xFFFFFFFF);
  static const double _alphaEpsilon = 0.5 / 255.0;

  /// 播放期间保留最近若干帧的快照，避免每次切段都重新释放和布局
  static const int _maxRetainedSnapshots = 3;

  final List<KeyframeFrame> frames;

  /// 单段过渡时长，所有段由同一个逻辑时钟驱动
  final Duration duration;
  final animation.Curve curve;
  final KeyframeTimeline timeline;
  final KeyframeLayerKeyResolver layerKeyOf;
  final KeyframeElementKeyResolver elementKeyOf;
  final KeyframeGroupKeyResolver groupKeyOf;
  final void Function(int index)? onFrameChanged;

  final KeyframeMatcher<KeyframeVisualElement> _matcher = const KeyframeMatcher();

  _RunningTransition? _transition;
  _KeyframeTimelineNode? _animationNode;
  bool _animationRegistered = false;
  int _timelineStepIndex = 0;
  (int, int)? _pendingTransition;
  final Map<int, _FrameSnapshot> _snapshots = {};
  final Map<(int, int), _CachedTransition> _transitionCache = {};
  final Set<int> _laidOutFrames = {};
  final List<int> _recentFrames = [];
  bool _retryScheduled = false;
  bool _playing = false;
  bool _disposed = false;
  bool _autoPlayPending;
  bool _autoPlayScheduled = false;
  late int _activeFrameIndex;

  /// 下一段的预取状态：先布局目标帧，再分阶段准备元素、匹配和绘制场景
  int? _prefetchStep;
  (int, int)? _prefetchPair;
  _RunningTransition? _prefetchRunning;
  int _prefetchStage = 0;

  TimingKeyframeView(
    super.context, {
    required List<KeyframeFrame> frames,
    this.duration = const Duration(milliseconds: 1000),
    this.curve = animation.Curves.easeInOutSine,
    KeyframeDirection direction = KeyframeDirection.normal,
    int? iterationCount = 1,
    bool autoPlay = true,
    this.layerKeyOf = defaultKeyframeLayerKey,
    this.elementKeyOf = defaultKeyframeElementKey,
    this.groupKeyOf = defaultKeyframeGroupKey,
    this.onFrameChanged,
  }) : assert(frames.isNotEmpty),
       frames = List.unmodifiable(frames),
       timeline = KeyframeTimeline(frameCount: frames.length, direction: direction, iterationCount: iterationCount),
       _autoPlayPending = autoPlay {
    _validateFrames();
    _activeFrameIndex = timeline.initialFrame;
    for (var index = 0; index < frames.length; index++) {
      final root = frames[index].root;
      root.zIndex = index;
      addViewInner(root, relayout: false);
    }
  }

  int get activeFrameIndex => _activeFrameIndex;

  KeyframeFrame get activeFrame => frames[_activeFrameIndex];

  bool get isPlaying => _playing;

  bool get isTransitioning => _transition != null || _pendingTransition != null;

  @internal
  bool paintsFrame(RenderNode child) {
    final transition = _transition;
    if (transition == null) return identical(child, activeFrame.root);
    return (1 - transition.progress > _alphaEpsilon && identical(child, frames[transition.from].root)) ||
        (transition.progress > _alphaEpsilon && identical(child, frames[transition.to].root));
  }

  double get transitionProgress => _transition?.progress ?? 0;

  KeyframeMatchResult<KeyframeVisualElement>? get currentMatchResult => _transition?.matchResult;

  void play() {
    if (_disposed || _playing || frames.length < 2) {
      return;
    }
    _autoPlayPending = false;
    _cancelTransition();
    _playing = true;
    if (timeline.stepCount == 0) {
      _playing = false;
      _setActiveFrame(timeline.initialFrame);
      return;
    }
    final node = _createTimelineNode();
    _setActiveFrame(timeline.initialFrame);
    if (_disposed || !identical(_animationNode, node)) return;
    final step = timeline.stepAt(0);
    _startTransition(step.from, step.to);
    if (_transition != null) _primeNextStep();
  }

  void stop() {
    _stopPlayback();
    _retainSnapshots({_activeFrameIndex});
  }

  void _stopPlayback() {
    _autoPlayPending = false;
    _playing = false;
    _cancelTransition();
  }

  void showFrame(int index) {
    _checkFrameIndex(index);
    _stopPlayback();
    _setActiveFrame(index);
    _retainSnapshots({index});
    _ensureLayout(index);
  }

  void transitionTo(int index) {
    _checkFrameIndex(index);
    _stopPlayback();
    if (index != _activeFrameIndex) {
      _createTimelineNode();
      _startTransition(_activeFrameIndex, index);
    } else {
      _retainSnapshots({_activeFrameIndex});
    }
  }

  @override
  void dispatchDraw(Canvas2 canvas) {
    final transition = _transition;
    if (transition == null) {
      _drawActiveFrame(canvas);
    } else if (transition.crossFadeFrames) {
      _drawFrame(canvas, transition.from, 1 - transition.progress);
      _drawFrame(canvas, transition.to, transition.progress);
    } else {
      _drawFrame(canvas, transition.from, 1 - transition.progress, skipMarks: true);
      _drawFrame(canvas, transition.to, transition.progress, skipMarks: true);
      transition.scene.draw(canvas, this, transition.progress);
    }
    _scheduleAutoPlayIfNeeded();
  }

  /// 空闲状态复用整帧 Picture，非关键帧动画触发的重绘不必重走整棵子树
  void _drawActiveFrame(Canvas2 canvas) {
    final snapshot = _snapshot(_activeFrameIndex);
    if (snapshot.volatile || !snapshot.frame.root.hasSize) {
      drawChild(frames[_activeFrameIndex].root, canvas);
      return;
    }
    _drawFrame(canvas, _activeFrameIndex, 1);
  }

  void _drawFrame(Canvas2 canvas, int index, double alpha, {bool skipMarks = false}) {
    if (alpha <= _alphaEpsilon) {
      return;
    }
    final snapshot = _snapshot(index);
    var picture = snapshot.pictureFor(skipMarks);
    var disposePicture = false;
    if (picture == null) {
      final version = snapshot.versionFor(skipMarks);
      if (skipMarks) snapshot.recordPaintVersions();
      final recorder = PictureRecorder();
      final recording = Canvas2.from(
        () {
          snapshot.invalidatePicture();
          repaint();
        },
        Canvas(recorder),
        nodeFilter: skipMarks ? (node) => node is! MarkView : null,
      );
      drawChild(frames[index].root, recording);
      picture = recorder.endRecording();
      if (snapshot.versionFor(skipMarks) == version && (!skipMarks || snapshot.areDecorationsCurrent)) {
        snapshot.storePicture(skipMarks, picture);
      } else {
        // 绘制中主动请求下一帧的内容使用即时 Picture，避免缓存冻结动态绘制
        snapshot.volatile = true;
        disposePicture = true;
      }
    }
    _saveAlpha(canvas, alpha);
    try {
      canvas.drawPicture(picture);
    } finally {
      _restoreAlpha(canvas, alpha);
      if (disposePicture) picture.dispose();
    }
  }

  @override
  Iterable<ViewNode> get layoutChildren sync* {
    final transition = _transition;
    final target = transition?.to ?? _pendingTransition?.$2;
    yield frames[_activeFrameIndex].root;
    if (target != null && target != _activeFrameIndex) yield frames[target].root;
    final prefetch = _prefetchTarget;
    if (prefetch != null && prefetch != _activeFrameIndex && prefetch != target) {
      yield frames[prefetch].root;
    }
  }

  @override
  bool allowsChildInteraction(RenderNode child) => !isTransitioning && identical(child, activeFrame.root);

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final running = _transition;
    if (running != null) {
      _suspendTransition(running);
    }
    if (changed || reason.isForce) _laidOutFrames.clear();
    super.onLayout(reason, changed, bounds);
    final prefetch = _prefetchTarget;
    if (prefetch != null) _laidOutFrames.add(prefetch);
    for (final index in _snapshots.keys.toList(growable: false)) {
      final snapshot = _snapshots[index]!;
      if (snapshot.layoutVersion != snapshot.frame.root.layoutVersion) {
        _invalidateTransitions(index);
        _snapshots.remove(index)!.dispose();
      }
    }
    _laidOutFrames.add(_activeFrameIndex);
    final pending = _pendingTransition;
    if (pending != null) {
      _laidOutFrames.add(pending.$2);
      _snapshot(pending.$1);
      _snapshot(pending.$2);
      _scheduleRetry();
    }
  }

  @override
  void onMemoryPressure() {
    super.onMemoryPressure();
    for (final snapshot in _snapshots.values) {
      snapshot.invalidatePicture();
    }
    if (!isTransitioning && _pendingTransition == null) {
      _retainSnapshots({_activeFrameIndex});
    }
  }

  @override
  void repaintChild(RenderNode child, List<Rect>? childDirtyList) {
    for (final snapshot in _snapshots.values) {
      if (identical(snapshot.frame.root, child)) snapshot.invalidateRepaintedPicture();
    }
    super.repaintChild(child, childDirtyList);
  }

  _FrameSnapshot _snapshot(int index) {
    final existing = _snapshots[index];
    if (existing != null) {
      _touchFrame(index);
      return existing;
    }
    final snapshot = _FrameSnapshot(frames[index], () => _invalidateFrame(index));
    _snapshots[index] = snapshot;
    _touchFrame(index);
    return snapshot;
  }

  void _touchFrame(int index) {
    _recentFrames.remove(index);
    _recentFrames.add(index);
  }

  int? get _prefetchTarget {
    final step = _prefetchStep;
    if (step == null) return null;
    final count = timeline.stepCount;
    if (count != null && step >= count) return null;
    return timeline.stepAt(step).to;
  }

  void _invalidateFrame(int index) {
    _invalidateTransitions(index);
    _snapshots[index]?.invalidateVisuals();
    final running = _transition;
    if (running != null && (running.from == index || running.to == index)) {
      _suspendTransition(running);
    }
    _scheduleRetry();
  }

  void _invalidateTransitions(int index) {
    _transitionCache.removeWhere((pair, _) => pair.$1 == index || pair.$2 == index);
    final pair = _prefetchPair;
    if (pair != null && (pair.$1 == index || pair.$2 == index)) {
      _resetPrefetch();
    }
  }

  void _retainSnapshots(Set<int> indices, {bool keepRecent = false}) {
    final keep = <int>{...indices};
    if (keepRecent) {
      for (final index in _recentFrames.reversed) {
        if (keep.length >= _maxRetainedSnapshots) break;
        if (_snapshots.containsKey(index)) keep.add(index);
      }
    }
    for (final index in _snapshots.keys.toList(growable: false)) {
      if (keep.contains(index)) continue;
      _invalidateTransitions(index);
      final snapshot = _snapshots.remove(index)!;
      snapshot.dispose();
      _laidOutFrames.remove(index);
      for (final view in snapshot.markViews) {
        if (view is CoreMarkView) view.releaseKeyframeResources();
      }
    }
    _recentFrames.removeWhere((index) => !_snapshots.containsKey(index));
  }

  void _suspendTransition(_RunningTransition running) {
    _pauseClock();
    _transition = null;
    _pendingTransition = (running.from, running.to);
  }

  void _pauseClock() {
    final node = _animationNode;
    if (node == null) return;
    node.pause();
    final scheduler = animScheduler;
    if (_animationRegistered && scheduler is SuspendableAnimScheduler) scheduler.suspendAnimation(node);
  }

  void _ensureLayout(int index) {
    if (hasSize && !_laidOutFrames.contains(index)) {
      frames[index].root.markSelfDirtyLayout(LayoutReason.childMounted);
      requestLayout(LayoutReason.childMounted);
    }
  }

  void _scheduleRetry() {
    if (_retryScheduled || _disposed || _pendingTransition == null) return;
    _retryScheduled = true;
    scheduleMicrotask(() {
      _retryScheduled = false;
      if (!_disposed) _tryStartTransition();
    });
  }

  void _tryStartTransition() {
    final pending = _pendingTransition;
    if (pending == null || _disposed) return;
    final source = _snapshot(pending.$1);
    final target = _snapshot(pending.$2);
    if (!source.isReady ||
        !target.isReady ||
        hasSize && (!_laidOutFrames.contains(pending.$1) || !_laidOutFrames.contains(pending.$2))) {
      _pauseClock();
      return;
    }
    _pendingTransition = null;
    _launchTransition(pending.$1, pending.$2);
  }

  void _startTransition(int from, int to) {
    _resetPrefetch();
    _pendingTransition = (from, to);
    _retainSnapshots({from, to}, keepRecent: _playing);
    _snapshot(from);
    _snapshot(to);
    _ensureLayout(from);
    _ensureLayout(to);
    _tryStartTransition();
  }

  void _launchTransition(int from, int to) {
    final node = _animationNode;
    if (node == null) return;
    final source = _snapshot(from);
    final target = _snapshot(to);
    final pair = (from, to);
    final cached = _transitionCache.remove(pair);
    final _RunningTransition running;
    if (cached != null && cached.matchesSnapshots(source, target)) {
      running = cached.running;
      _transitionCache[pair] = cached;
    } else {
      running = _RunningTransition(
        from: from,
        to: to,
        match: () => _matcher.match(
          source.items ??= _collectVisualItems(source),
          target.items ??= _collectVisualItems(target),
        ),
        crossFadeFrames: _computeCrossFadeFrames(from, to),
      );
      if (_transitionCache.length >= 2) _transitionCache.remove(_transitionCache.keys.first);
      _transitionCache[pair] = _CachedTransition(source, target, running);
    }
    // 可见段保持启动时的键校验和匹配快照，追赶中已经结束的段不准备匹配
    final durationMicros = duration.inMicroseconds;
    if (!_animationRegistered ||
        durationMicros <= 0 ||
        node.elapsedMicros < (_timelineStepIndex + 1) * durationMicros) {
      running.prepareMatch();
    }
    running.progress = _progressAt(node);
    _transition = running;
    node.resume();
    if (!_animationRegistered) {
      _animationRegistered = true;
      addAnimation(node);
    } else {
      final scheduler = animScheduler;
      if (scheduler is SuspendableAnimScheduler) scheduler.resumeAnimation(node);
    }
  }

  bool _computeCrossFadeFrames(int from, int to) {
    return _viewTreeOf(
          frames[from].root,
        )
        .followedBy(_viewTreeOf(frames[to].root))
        .any(
          (node) =>
              node.opacity != 1 || node.colorFilter != null || node is MarkView && node.mark.backgroundColor != null,
        );
  }

  void _resetPrefetch() {
    _prefetchStep = null;
    _prefetchPair = null;
    _prefetchRunning = null;
    _prefetchStage = 0;
  }

  /// 提前创建下一段目标帧的快照并触发布局，把切段时的布局开销移到当前段内
  void _primeNextStep() {
    if (_disposed || !_playing) return;
    final next = _timelineStepIndex + 1;
    final count = timeline.stepCount;
    if (count != null && next >= count) return;
    if (_prefetchStep == next) return;
    _resetPrefetch();
    final step = timeline.stepAt(next);
    _prefetchStep = next;
    _prefetchPair = (step.from, step.to);
    _snapshot(step.to);
    _ensureLayout(step.to);
  }

  /// 分阶段准备下一段：元素采集、匹配、绘制场景都在当前段内完成
  void _prepareNextStep(double progress) {
    if (_disposed || !_playing) return;
    final next = _timelineStepIndex + 1;
    final count = timeline.stepCount;
    if (count != null && next >= count) return;
    if (_prefetchStep != next) {
      _primeNextStep();
      if (_prefetchStep != next) return;
    }
    if (_prefetchStage >= 3) return;
    if (_prefetchStage >= 2) {
      if (progress < 0.75) return;
      // 预先构建场景（视口剔除和空间索引仍在首帧按需完成）
      _prefetchRunning!.scene;
      _prefetchStage = 3;
      return;
    }
    if (progress < 0.25) return;
    final step = timeline.stepAt(next);
    final source = _snapshot(step.from);
    final target = _snapshot(step.to);
    if (!source.isReady || !target.isReady) return;
    source.items ??= _collectVisualItems(source);
    target.items ??= _collectVisualItems(target);
    if (_prefetchStage < 1) _prefetchStage = 1;
    if (progress < 0.5) return;
    final pair = (step.from, step.to);
    final crossFade = _computeCrossFadeFrames(step.from, step.to);
    final existing = _transitionCache[pair];
    if (existing != null && existing.matches(source, target, crossFade)) {
      _prefetchRunning = existing.running;
      _prefetchStage = 2;
      return;
    }
    final running = _RunningTransition(
      from: step.from,
      to: step.to,
      match: () => _matcher.match(source.items!, target.items!),
      crossFadeFrames: crossFade,
    );
    running.prepareMatch();
    _prefetchRunning = running;
    if (_transitionCache.length >= 2) _transitionCache.remove(_transitionCache.keys.first);
    _transitionCache[pair] = _CachedTransition(source, target, running);
    _prefetchStage = 2;
  }

  _KeyframeTimelineNode _createTimelineNode() {
    final node = _KeyframeTimelineNode(key: this, onAdvance: _advanceTimeline);
    node.addAnimListener(
      AnimNodeListener(
        onComplete: (animation) {
          if (identical(_animationNode, node)) {
            _animationNode = null;
            _animationRegistered = false;
            _playing = false;
            _transition = null;
            _pendingTransition = null;
          }
        },
      ),
    );
    _timelineStepIndex = 0;
    _animationNode = node;
    return node;
  }

  double _progressAt(_KeyframeTimelineNode node) {
    final durationMicros = duration.inMicroseconds;
    if (durationMicros <= 0) return 0;
    final raw = ((node.elapsedMicros - _timelineStepIndex * durationMicros) / durationMicros).clamp(0.0, 1.0);
    return curve.transform(raw);
  }

  AnimFrameResult _advanceTimeline(_KeyframeTimelineNode node) {
    final durationMicros = duration.inMicroseconds;
    while (!_disposed && identical(_animationNode, node)) {
      final running = _transition;
      if (running == null) return AnimFrameResult.continueTick;
      final completed = durationMicros <= 0 || node.elapsedMicros >= (_timelineStepIndex + 1) * durationMicros;
      running.progress = completed ? curve.transform(1) : _progressAt(node);
      if (!completed) {
        _prepareNextStep(running.progress);
        return AnimFrameResult.repaint;
      }

      _transition = null;
      _setActiveFrame(running.to);
      if (_disposed || !identical(_animationNode, node)) return AnimFrameResult.completedNoRepaint;
      _timelineStepIndex++;
      final count = timeline.stepCount;
      if (!_playing || count != null && _timelineStepIndex >= count) {
        _resetPrefetch();
        _retainSnapshots({_activeFrameIndex});
        _animationNode = null;
        _animationRegistered = false;
        _playing = false;
        return AnimFrameResult.completed;
      }

      final step = timeline.stepAt(_timelineStepIndex);
      _startTransition(step.from, step.to);
      if (_transition != null) _primeNextStep();
      if (_disposed || !identical(_animationNode, node)) return AnimFrameResult.completedNoRepaint;
      if (_transition == null) {
        // 尚未准备好的段从边界暂停，布局等待不计入后续播放时间
        node.elapsedMicros = durationMicros > 0 ? _timelineStepIndex * durationMicros : 0;
        return AnimFrameResult.repaint;
      }
      // 零时长循环每次 tick 最多推进一段，避免无限循环阻塞调度器
      if (durationMicros <= 0) return AnimFrameResult.repaint;
    }
    return AnimFrameResult.completedNoRepaint;
  }

  List<KeyframeVisualItem<KeyframeVisualElement>> _collectVisualItems(_FrameSnapshot snapshot) {
    final frame = snapshot.frame;
    final result = <KeyframeVisualItem<KeyframeVisualElement>>[];
    final markViews = snapshot.markViews;
    for (var viewIndex = 0; viewIndex < markViews.length; viewIndex++) {
      final view = markViews[viewIndex];
      final scopeKey = layerKeyOf(frame, view, viewIndex);
      final elements = view.getAllElements().whereType<MarkElement>().where((element) => !element.removed).toList()
        ..sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
      for (final element in elements) {
        result.add(
          KeyframeVisualItem(
            value: KeyframeVisualElement(frame: frame, view: view, element: element),
            scopeKey: scopeKey,
            key: elementKeyOf(frame, view, element),
            groupKey: groupKeyOf(frame, view, element),
          ),
        );
      }
    }
    return result;
  }

  void _cancelTransition() {
    _resetPrefetch();
    _pendingTransition = null;
    final node = _animationNode;
    _animationNode = null;
    final registered = _animationRegistered;
    _animationRegistered = false;
    _transition = null;
    if (node != null) {
      node.stop();
      if (registered) {
        removeAnimation(node);
      } else {
        node.dispose();
      }
    }
    if (!_disposed && hasSize) {
      repaint(dirty: [selfBox]);
    }
  }

  void _setActiveFrame(int index) {
    if (_activeFrameIndex == index) {
      if (hasSize) {
        repaint(dirty: [selfBox]);
      }
      return;
    }
    _snapshot(_activeFrameIndex);
    _activeFrameIndex = index;
    onFrameChanged?.call(index);
    if (hasSize) {
      repaint(dirty: [selfBox]);
    }
  }

  void _scheduleAutoPlayIfNeeded() {
    if (!_autoPlayPending || _autoPlayScheduled || _disposed) {
      return;
    }
    _autoPlayScheduled = true;
    scheduleMicrotask(() {
      _autoPlayScheduled = false;
      if (_autoPlayPending && !_disposed) {
        play();
      }
    });
  }

  void _validateFrames() {
    final frameKeys = <Object>{};
    final roots = Set<ViewNode>.identity();
    final allNodes = Set<ViewNode>.identity();
    for (final frame in frames) {
      if (!frameKeys.add(frame.key)) {
        throw StateError('Duplicate keyframe key(${frame.key}).');
      }
      if (!roots.add(frame.root)) {
        throw StateError('A keyframe root can only belong to one frame.');
      }
      if (frame.root.parent != null) {
        throw StateError('Keyframe root(${frame.key}) already has a parent.');
      }
      for (final node in _viewTreeOf(frame.root)) {
        if (!allNodes.add(node)) {
          throw StateError('Keyframe frame(${frame.key}) shares a view node with another frame.');
        }
      }
    }
  }

  Iterable<ViewNode> _viewTreeOf(ViewNode root) sync* {
    yield root;
    if (root is ViewGroupNode) {
      for (final child in root.children) {
        yield* _viewTreeOf(child);
      }
    }
  }

  void _checkFrameIndex(int index) {
    if (index < 0 || index >= frames.length) {
      throw RangeError.index(index, frames, 'index');
    }
  }

  void _saveAlpha(Canvas2 canvas, double alpha) {
    if (alpha >= 1) {
      return;
    }
    _alphaPaint.color = _alphaColor.withValues(alpha: alpha);
    final bounds = hasSize && selfBox.isFinite && !selfBox.isEmpty ? selfBox : null;
    canvas.saveLayer(bounds, _alphaPaint);
  }

  void _restoreAlpha(Canvas2 canvas, double alpha) {
    if (alpha < 1) {
      canvas.restore();
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _playing = false;
    _cancelTransition();
    _resetPrefetch();
    for (final snapshot in _snapshots.values) {
      snapshot.dispose();
    }
    _snapshots.clear();
    _recentFrames.clear();
    _transitionCache.clear();
    super.dispose();
  }
}

class _FrameSnapshot {
  final KeyframeFrame frame;
  final List<MarkView> markViews;
  final void Function() onChanged;
  final int layoutVersion;
  final List<ViewNode> _decorationNodes = [];
  final List<(int, int)> _paintVersions = [];
  List<KeyframeVisualItem<KeyframeVisualElement>>? items;

  /// 完整内容与隐藏 Mark 的装饰内容各自缓存，切换绘制模式时无需重录
  Picture? _fullPicture;
  Picture? _decorationPicture;
  int _fullPictureVersion = 0;
  int _decorationPictureVersion = 0;

  /// 内容在录制期间主动请求重绘时标记为易变，空闲绘制退回直接遍历
  bool volatile = false;
  int visualVersion = 0;

  _FrameSnapshot(this.frame, this.onChanged)
    : markViews = frame.markViews.toList(growable: false),
      layoutVersion = frame.root.layoutVersion {
    void collect(ViewNode node) {
      if (node is MarkView) return;
      _decorationNodes.add(node);
      if (node is ViewGroupNode) {
        for (final child in node.children) {
          collect(child);
        }
      }
    }

    collect(frame.root);
    for (final view in markViews) {
      view.addKeyframeListener(onChanged);
    }
  }

  bool get isReady => frame.root.hasSize && markViews.every((view) => view.isKeyframeReady);

  Picture? pictureFor(bool skipMarks) => skipMarks ? _decorationPicture : _fullPicture;

  int versionFor(bool skipMarks) => skipMarks ? _decorationPictureVersion : _fullPictureVersion;

  void storePicture(bool skipMarks, Picture picture) {
    if (skipMarks) {
      _decorationPicture?.dispose();
      _decorationPicture = picture;
    } else {
      _fullPicture?.dispose();
      _fullPicture = picture;
    }
  }

  void recordPaintVersions() {
    _paintVersions.clear();
    for (final node in _decorationNodes) {
      _paintVersions.add((node.paintVersion, node.layoutVersion));
    }
  }

  void invalidateRepaintedPicture() {
    invalidatePicture(skipMarks: false);
    if (_decorationPicture != null && !areDecorationsCurrent) {
      invalidatePicture(skipMarks: true);
    }
  }

  bool get areDecorationsCurrent {
    if (_paintVersions.length != _decorationNodes.length) return false;
    for (var index = 0; index < _decorationNodes.length; index++) {
      final node = _decorationNodes[index];
      if (_paintVersions[index] != (node.paintVersion, node.layoutVersion)) {
        return false;
      }
    }
    return true;
  }

  /// 不传 [skipMarks] 时同时失效两种缓存
  void invalidatePicture({bool? skipMarks}) {
    if (skipMarks != true) {
      _fullPictureVersion++;
      _fullPicture?.dispose();
      _fullPicture = null;
    }
    if (skipMarks != false) {
      _decorationPictureVersion++;
      _decorationPicture?.dispose();
      _decorationPicture = null;
    }
  }

  void invalidateVisuals() {
    visualVersion++;
    items = null;
    invalidatePicture(skipMarks: false);
    volatile = false;
  }

  void dispose() {
    for (final view in markViews) {
      view.removeKeyframeListener(onChanged);
    }
    items = null;
    invalidatePicture();
  }
}

class _CachedTransition {
  final _FrameSnapshot source;
  final _FrameSnapshot target;
  final int sourceVersion;
  final int targetVersion;
  final _RunningTransition running;

  _CachedTransition(this.source, this.target, this.running)
    : sourceVersion = source.visualVersion,
      targetVersion = target.visualVersion;

  bool matchesSnapshots(_FrameSnapshot from, _FrameSnapshot to) =>
      identical(source, from) &&
      identical(target, to) &&
      sourceVersion == from.visualVersion &&
      targetVersion == to.visualVersion;

  bool matches(_FrameSnapshot from, _FrameSnapshot to, bool crossFade) =>
      matchesSnapshots(from, to) && running.crossFadeFrames == crossFade;
}

class _RunningTransition {
  final int from;
  final int to;
  final KeyframeMatchResult<KeyframeVisualElement> Function() match;
  KeyframeMatchResult<KeyframeVisualElement>? _result;
  KeyframeTransitionScene? _scene;
  final bool crossFadeFrames;
  double progress = 0;

  _RunningTransition({required this.from, required this.to, required this.match, required this.crossFadeFrames});

  KeyframeMatchResult<KeyframeVisualElement> get matchResult => _result ??= match();

  void prepareMatch() => _result ??= match();

  KeyframeTransitionScene get scene => _scene ??= KeyframeTransitionScene(matchResult);
}

class _KeyframeTimelineNode extends BaseAnimNode {
  final AnimFrameResult Function(_KeyframeTimelineNode node) onAdvance;
  int elapsedMicros = 0;
  bool _paused = true;
  bool _rebaseTime = true;

  _KeyframeTimelineNode({required this.onAdvance, super.key});

  void pause() => _paused = true;

  void resume() {
    if (_paused) {
      _paused = false;
      _rebaseTime = true;
    }
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    if (_paused) return AnimFrameResult.continueTick;
    if (_rebaseTime) {
      _rebaseTime = false;
    } else if (deltaMicros > 0) {
      elapsedMicros += deltaMicros;
    }
    return onAdvance(this);
  }
}
