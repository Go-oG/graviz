import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

/// 运行时过滤条件
/// 返回 true 表示当前 Datum 可以进入渲染数据帧
typedef DatumTester = bool Function(Context context, Mark mark, Datum datum);

/// 管理从数据源、编码、比例尺到渲染节点的更新。
/// 后置变换和交互过滤都可能裁剪行，必须各自从上游的完整序列开始。
final class DataManager extends AbstractDisposable with DisposerMixin {
  final Context context;

  /// 始终读取最新 [Context.option]，避免运行时结构兼容更新后持有过期配置引用
  ChartOption get option => context.option;

  /// 根据完整数据同步 离散图例和连续图例
  final legendManager = LegendManager();

  /// 负责比例尺构建以及比例尺前后的 MarkTransform
  final scalePipeline = ScalePipeline();

  /// 保存渲染阶段实际使用的 LeafElement
  final markElementStore = MarkElementStore();

  // 运行时 Mark 的顺序只在重建 Composition 时变化。
  final Map<Mark, int> _markIndices = {};
  bool _hasGlobalTransforms = false;

  /// 编码后的原始序列，供值域、图例和后置变换重复使用。
  final Map<Mark, DataFrame> _encodedFrames = {};

  /// 完成后置变换的结果，未改变序列时与 [_encodedFrames] 复用同一帧。
  final Map<Mark, DataFrame> _dataFrameMap = {};

  /// 取数失败后旧帧缺少本次变更，下次提交必须重新读取该 Mark 的全部数据
  final Set<Mark> _failedFetchMarks = Set.identity();

  /// 每个 Mark 对应的可渲染数据结果
  /// 没有过滤条件时直接复用完整 DataFrame
  /// 有过滤条件时只替换 DataFrame 中的 Datum 列表
  final Map<Mark, DataFrame> _renderDataFrameMap = {};

  late final UnmodifiableMapView<Mark, DataFrame> _markDataMapView = UnmodifiableMapView(_renderDataFrameMap);

  /// 按 filterId 保存的运行时过滤条件
  /// 同一个 Mark 上的多个过滤条件按照 AND 关系组合
  final Map<Object, _FilterSnap> _runtimeFilters = {};

  /// 按 Mark 预聚合的过滤器索引，避免每次渲染帧同步重复扫描全部过滤器
  final Map<Mark, List<DatumTester>> _markFilterIndex = {};
  final Map<Mark, List<DatumTester>> _relayoutFilters = {};

  /// 数据管线处于取数后至属性填充/PostTransform 完成前的中间态标记
  /// 期间到达的运行时过滤仅更新条件并延后刷新，避免渲染半成品 DataFrame
  bool _hasUncommittedFrames = false;
  final Set<Mark> _deferredFilterRefreshMarks = Set<Mark>.identity();

  /// Composition 数据事件合并状态，避免高频提交或共享数据源引发重复全量计算
  bool _compositionFullComputePending = false;
  bool _compositionFullComputeScheduled = false;

  /// 管理普通 Mark 使用的 DataProvider 及其数据变更订阅
  late final providerManager = DataProviderManager(onCommit: _handleDataEvent, onError: _reportError);

  /// 管理 Facet 和 Repeat 等 Composition 自身依赖的数据源
  late final compositionProviderManager = DataProviderManager(
    onCommit: _handleCompositionDataEvent,
    onError: _reportError,
  );

  /// 合并同一调度周期内的数据变更并串行执行刷新任务
  /// token 用于识别已过期的异步计算
  /// Context 销毁后旧任务不能再提交结果
  late final _updateScheduler = UpdateScheduler(
    context: context,
    isDisposed: () => isDisposed,
    isActive: _isActive,
    onError: _reportError,
    onFlush: _flushPendingUpdates,
    onFlushUntil: _flushPendingUpdates,
  );

  DataManager(this.context, [ChartOption? _]) {
    addDispose(_updateScheduler);
    addDispose(compositionProviderManager);
    addDispose(providerManager);
    addDispose(markElementStore);
    addDispose(legendManager);
    addDispose(
      context.actionDispatcher.addHandler(
        ProxyActionHandler(actionTypes: const [SetFilterAction, ClearFilterAction], call: _handleFilterAction),
      ),
    );
  }

  /// 当前渲染层可见的数据帧只读视图
  UnmodifiableMapView<Mark, DataFrame> get markDataMap => _markDataMapView;

  /// 当前 MarkStore 中渲染节点的只读视图
  UnmodifiableMapView<Mark, List<LeafElement>> get markNodeMap => markElementStore.markNodeMap;

  /// 返回指定 Mark 当前参与渲染的 LeafElement
  Iterable<LeafElement> markNodes(Mark mark) => markElementStore.markNodes(mark);

  /// 返回指定 Mark 通过运行时过滤后的 Datum
  Iterable<Datum> markDatums(Mark mark) => _renderDataFrameMap[mark]?.datumList ?? const <Datum>[];

  /// 返回指定 Mark 未应用运行时过滤的完整 Datum
  Iterable<Datum> allMarkDatums(Mark mark) => _dataFrameMap[mark]?.datumList ?? const <Datum>[];

  /// 按 MarkStore 顺序惰性遍历全部渲染节点
  Iterable<LeafElement> get orderNodeIterable => markElementStore.orderNodeIterable;

  /// 按 MarkStore 顺序创建全部渲染节点快照
  List<LeafElement> get orderNodeSnapshot => markElementStore.orderNodeSnapshot;

  /// 判断数据层或节点层是否仍持有指定 Mark
  bool containsMark(Mark mark) => _dataFrameMap.containsKey(mark) || markElementStore.containsMark(mark);

  Future<void> fullCompute() => _updateScheduler.run(_fullCompute);

  Future<void> _fullCompute(Object token) async {
    _compositionFullComputePending = false;
    final snapshotVersion = _updateScheduler.beginFlushSnapshot();
    _updateScheduler.clearPending();

    await compositionProviderManager.sync(_compositionSources(option));
    if (!_isActive(token)) return;
    context.rebuildCompositionRuntime();
    final marks = context.marks;
    await providerManager.sync(marks);
    if (!_isActive(token)) return;

    _hasUncommittedFrames = true;
    try {
      _syncActiveMarks(marks);
      final fetched = _fetchMarksBatch(marks, token);
      if (fetched != null) await fetched;
      if (!_isActive(token)) return;

      // 全量计算已覆盖所有活动 Mark，无需再合并各阶段返回的受影响集合
      scalePipeline.fullBuild(context, marks);
      if (!_isActive(token)) return;
      scalePipeline.applyTransformsBefore(context, marks, _encodedFrames);
      if (!_isActive(token)) return;

      // 图例始终读取过滤前的完整数据
      legendManager.syncLegends(context, marks, _encodedFrames);
      if (!_isActive(token)) return;

      for (final mark in marks) {
        _fillAttrs(mark);
      }
      final postResult = scalePipeline.applyTransformsPost(context, marks, _dataFrameMap);
      if (postResult is Future<UniqueList<Mark>>) await postResult;
    } finally {
      _hasUncommittedFrames = false;
    }

    if (!_isActive(token)) return;
    _deferredFilterRefreshMarks.clear();
    marks.forEach(_syncRenderFrame);
    markElementStore.fullBuild(context, marks, _renderDataFrameMap);
    if (context.viewManager.rootView != null) {
      context.viewManager.buildViewTree(context, option);
    }
    _requestLayoutForMarks(marks);
    _updateScheduler.markFlushed(snapshotVersion);
  }

  /// 组合可以嵌套。只订阅参与分面或矩阵的源数据，避免普通图层触发整棵树重建。
  static List<Mark> _compositionSources(ChartOption option) {
    final coords = <String>{};
    final sources = <Mark>{};
    void visit(Composition node) {
      switch (node) {
        case FaceComposition():
          coords.addAll(node.coord);
        case RepeatMatrix():
          sources.addAll(node.marks);
        case SpaceFlex():
          for (final item in node.children) {
            visit(item.composition);
          }
        case SpaceLayer():
          for (final item in node.children) {
            visit(item.child);
          }
      }
    }

    visit(option.composition);
    if (coords.isNotEmpty) {
      sources.addAll(option.marks.where((mark) => coords.contains(option.coordKeyOfMark(mark))));
    }
    return sources.toList(growable: false);
  }

  void _syncActiveMarks(List<Mark> marks) {
    _markIndices.clear();
    _hasGlobalTransforms = false;
    for (final (index, mark) in marks.indexed) {
      _markIndices[mark] = index;
      if (!DataFrame.hasOnlyDefaultTransforms(mark)) _hasGlobalTransforms = true;
    }
    bool inactive(Mark mark) => !_markIndices.containsKey(mark);
    _failedFetchMarks.removeWhere(inactive);
    for (final mark in _dataFrameMap.keys.where(inactive).toList()) {
      _encodedFrames.remove(mark);
      _dataFrameMap.remove(mark);
      _renderDataFrameMap.remove(mark);
      markElementStore.remove(mark);
    }
    if (_markFilterIndex.keys.any(inactive) || _relayoutFilters.keys.any(inactive)) {
      _runtimeFilters.removeWhere((_, entry) {
        entry.marks.removeWhere(inactive);
        return entry.marks.isEmpty;
      });
      _rebuildMarkFilterIndex();
    }
  }

  /// 同步构建不创建 Future，异步构建并行等待，最后按目标顺序一次性提交
  Future<void>? _fetchMarksBatch(List<Mark> targets, Object token, {UniqueList<Mark>? dirtyMarks}) {
    if (targets.isEmpty || !_isActive(token)) return null;
    final frames = List<DataFrame?>.filled(targets.length, null);
    List<Future<void>>? pending;
    for (var i = 0; i < targets.length; i++) {
      if (!_isActive(token)) return null;
      final mark = targets[i];
      try {
        final filters = _relayoutFilters[mark];
        final frame = DataFrame.build(
          context,
          mark,
          _markIndices[mark]!,
          filter: filters == null ? null : (c, m, datum) => filters.every((f) => f(c, m, datum)),
        );
        if (frame is Future<DataFrame>) {
          (pending ??= []).add(
            frame.then<void>(
              (value) => frames[i] = value,
              onError: (Object error, StackTrace stack) {
                _reportError('Error fetching data for Mark($mark)', error, stack);
              },
            ),
          );
        } else {
          frames[i] = frame;
        }
      } catch (error, stack) {
        _reportError('Error fetching data for Mark($mark)', error, stack);
      }
    }

    void commit() {
      if (!_isActive(token)) return;
      for (var i = 0; i < frames.length; i++) {
        final mark = targets[i];
        final frame = frames[i];
        if (frame == null) {
          _failedFetchMarks.add(mark);
          continue;
        }
        _commitFrame(mark, frame);
        // 新建的 Datum 尚未填充属性，即使版本相同也必须完成后续阶段。
        dirtyMarks?.add(mark);
      }
    }

    if (pending != null) return Future.wait(pending).then((_) => commit());
    commit();
    return null;
  }

  void _commitFrame(Mark mark, DataFrame frame, {DataFramePatchResult? patch, _UpdateBatch? batch}) {
    final channels = context.encodeManager.channelSet(mark)?.channelList;
    if (channels != null) {
      DiffResult<Datum>? diff;
      DiffResult<Datum>? legendDiff;
      for (final channel in channels) {
        final visual = !channel.dim.isPosDim;
        final rows = visual ? frame.legendDatums : frame.datumList;
        if (channel.usesDomainDiff) {
          DiffResult<Datum> changes() => Diff.diffData(
            patch?.oldRangeDatums ?? (visual ? _encodedFrames[mark]?.legendDatums : _encodedFrames[mark]?.datumList),
            patch?.newRangeDatums ?? rows,
          );
          channel.trackingDomainData(visual ? (legendDiff ??= changes()) : (diff ??= changes()));
        } else if (!channel.trackDomainRows(rows, patch: patch)) {
          continue;
        }
        if (batch != null) {
          final key = context.scaleManager.keyOf(ScaleBinding(mark: mark, encoder: channel.encoder));
          if (key == null || channel.usesDomainDiff) {
            batch.dirtyKeys = null;
          } else {
            batch.dirtyKeys?.add(key);
          }
        }
      }
    }
    _encodedFrames[mark] = frame;
    _dataFrameMap[mark] = frame;
    _failedFetchMarks.remove(mark);
  }

  /// 与数据提交串行，复用编码行，只重新构建目标比例尺和相关图层。
  @internal
  Future<void> setViewportDomains(Object owner, Map<String, (double, double)> domains) =>
      _updateScheduler.run((token) async {
        final scales = context.scaleManager;
        final keys = scales.updateViewportDomains(owner, domains);
        if (keys.isEmpty) return;
        final batch = _UpdateBatch()..dirtyKeys = keys;
        batch.affected.addAll(keys.expand(scales.marksForScale));
        if (batch.affected.isEmpty) return;
        await _applyAndPublish(batch, token);
      });

  /// 等待已提交的事件进入调度器，不提前结束显式配置的延时合并窗口。
  Future<void> flushNow() async {
    if (isDisposed) return;
    await compositionProviderManager.waitForCommits();
    await providerManager.waitForCommits();
    if (_compositionFullComputePending) _runCoalescedCompositionCompute();
    await _updateScheduler.flushNow();
  }

  void _fillAttrs(Mark mark, [List<IntRange>? ranges, Set<String> changedKeys = const {}]) {
    final frame = _encodedFrames[mark];
    if (frame == null) return;
    // 共享比例尺变化时，兄弟 Mark 并未重新取数。恢复上次 PostScaled 前的行序列。
    _dataFrameMap[mark] = frame;
    final rows = frame.datumList;
    final channels = context.encodeManager.channelSet(mark)?.channelList;
    if (rows.isEmpty || channels == null) return;
    for (final channel in channels) {
      final rescaled =
          changedKeys.isNotEmpty &&
          changedKeys.contains(context.scaleManager.keyOf(ScaleBinding(mark: mark, encoder: channel.encoder)));
      if (!rescaled && ranges != null && channel is RangeFillChannel) {
        if (ranges.isNotEmpty) (channel as RangeFillChannel).fillDatumAttrRanges(context, mark, rows, ranges);
      } else {
        channel.fillDatumAttr(context, mark, rows);
      }
    }
  }

  void _requestLayoutForMarks(Iterable<Mark> marks) {
    for (final mark in marks) {
      context.viewManager.markViewMap[mark]?.requestLayout(LayoutReason.dataChange);
    }
  }

  /// 每轮只消费本次快照，异步阶段收到的提交留给下一轮。
  Future<void> _flushPendingUpdates(Object token, [int? targetVersion]) async {
    while (_isActive(token) && _updateScheduler.shouldFlushUntil(targetVersion)) {
      final version = _updateScheduler.beginFlushSnapshot();
      final pending = _updateScheduler.takePending();
      final batch = _UpdateBatch();
      await _applyAndPublish(batch, token, pending: pending);
      if (!_isActive(token)) return;
      _updateScheduler.markFlushed(version);
    }
  }

  Future<void> _applyAndPublish(_UpdateBatch batch, Object token, {Map<Mark, MarkDirtyState>? pending}) async {
    _hasUncommittedFrames = true;
    try {
      if (pending != null) {
        final fetched = _collectUpdates(pending, batch, token);
        if (fetched != null) await fetched;
        if (!_isActive(token)) return;
      }
      if (batch.affected.isNotEmpty) {
        final post = _applyUpdates(batch, token);
        if (post != null) {
          final changed = post is Future<UniqueList<Mark>> ? await post : post;
          if (!_isActive(token)) return;
          batch.rebuild.addAll(changed.where(_markIndices.containsKey));
        }
      }
    } finally {
      _hasUncommittedFrames = false;
    }
    if (_isActive(token)) _publishUpdates(batch);
  }

  Future<void>? _collectUpdates(Map<Mark, MarkDirtyState> pending, _UpdateBatch batch, Object token) {
    final targets = <Mark>[];
    for (final entry in pending.entries) {
      final mark = entry.key;
      final index = _markIndices[mark];
      if (index == null) continue;
      final state = entry.value;
      if (!state.fullDirty && _tryRangePatch(mark, index, state.ranges, batch)) continue;
      targets.add(mark);
    }
    if (targets.isEmpty) return null;
    batch.dirtyKeys = null;
    batch.legendChanged = true;
    return _fetchMarksBatch(targets, token, dirtyMarks: batch.affected);
  }

  /// 局部编码依赖原始行索引。过滤只改变渲染索引，仍可复用完整帧中的未变行。
  bool _tryRangePatch(Mark mark, int index, List<IntRange> ranges, _UpdateBatch batch) {
    final old = _encodedFrames[mark];
    if (old == null || _failedFetchMarks.contains(mark)) return false;
    final channels = context.encodeManager.channelSet(mark)?.channelList;
    if (channels == null ||
        channels.isEmpty ||
        channels.any((c) => c is! RangeFillChannel || (c.usesDomainDiff && mark.transforms.isNotEmpty))) {
      return false;
    }

    final merged = ranges.length > 1 ? Range.mergeRanges(ranges) : ranges;
    final DataFramePatchResult? patch;
    try {
      patch = DataFrame.tryPatchRanges(context, mark, index, old, merged);
    } catch (error, stack) {
      _reportError('Error patching data for Mark($mark)', error, stack);
      return false;
    }
    if (patch == null) return false;

    final legend = option.legend;
    if (legend?.preserveSelectionOnDataChange == false || legend?.valueFun != null) batch.legendChanged = true;
    if (!batch.legendChanged && legendManager.tracksDiscreteKeys(mark)) {
      final hasSymbols = channels.any((c) => c.dim == Dim.style || c.dim == Dim.shape);
      for (var i = 0; i < patch.oldRangeDatums.length; i++) {
        final oldRow = patch.oldRangeDatums[i];
        final newRow = patch.newRangeDatums[i];
        final oldKey = oldRow.rawSeriesKey();
        final newKey = newRow.rawSeriesKey();
        // 显式系列名可以保持不变，但代表该系列的行可能换了颜色或形状。
        if (oldKey != newKey ||
            oldKey.dim != newKey.dim ||
            (hasSymbols &&
                (oldRow.rowDimData(Dim.style) != newRow.rowDimData(Dim.style) ||
                    oldRow.rowDimData(Dim.shape) != newRow.rowDimData(Dim.shape)))) {
          batch.legendChanged = true;
          break;
        }
      }
    }
    _commitFrame(mark, patch.frame, patch: patch, batch: batch);
    if (mark.transforms.isNotEmpty) batch.postPatches[mark] = patch.newRangeDatums;
    batch.affected.add(mark);
    batch.ranges[mark] = merged;
    if (!_canPatchNodes(mark, old)) batch.rebuild.add(mark);
    return true;
  }

  bool _canPatchNodes(Mark mark, DataFrame frame) =>
      !_markFilterIndex.containsKey(mark) && markElementStore.isSyncedWithFrame(mark, frame);

  void _includeScaleChanges(_UpdateBatch batch, ScaleBuildResult result, {required bool rangeOnly}) {
    final marks = rangeOnly ? result.changedScaleMarks : result.affectedMarks;
    batch.affected.addAll(marks.where(_markIndices.containsKey));
    for (final mark in result.changedScaleMarks) {
      final frame = _encodedFrames[mark];
      if (frame == null || !rangeOnly || !DataFrame.isSimplePosition(context, mark)) {
        batch.legendChanged = true;
        batch.ranges.remove(mark);
        continue;
      }
      // 共享比例尺的兄弟 Mark 未替换行，仅需重填变化的通道。
      if (!batch.ranges.containsKey(mark)) {
        batch.ranges[mark] = const [];
        if (!_canPatchNodes(mark, frame)) batch.rebuild.add(mark);
      }
      if (legendManager.positionScaleAffectsLegend(context, mark)) batch.legendChanged = true;
    }
  }

  /// 先同步所有受影响的比例尺和图例，再填充属性并执行跨 Mark 变换。
  FutureOr<UniqueList<Mark>>? _applyUpdates(_UpdateBatch batch, Object token) {
    final marks = context.marks;
    final affected = batch.affected;
    final dirtyKeys = _hasGlobalTransforms ? null : batch.dirtyKeys;
    ScaleBuildResult? scales;
    if (dirtyKeys == null || dirtyKeys.isNotEmpty) {
      scales = scalePipeline.incrementalBuild(context, marks, affected, dirtyKeys: dirtyKeys);
      if (!_isActive(token)) return null;
      if (scales != null) _includeScaleChanges(batch, scales, rangeOnly: dirtyKeys != null);
      if (_hasGlobalTransforms) {
        final changed = scalePipeline.applyTransformsBefore(context, marks.where(affected.contains), _encodedFrames);
        if (!_isActive(token)) return null;
        if (changed.isNotEmpty) batch.legendChanged = true;
        for (final mark in changed) {
          if (!_markIndices.containsKey(mark)) continue;
          affected.add(mark);
          batch.ranges.remove(mark);
        }
      }
    }

    if (batch.legendChanged) {
      legendManager.syncLegends(context, marks, _encodedFrames);
      if (!_isActive(token)) return null;
    }

    // 有变换时保持与全量管线一致的 Mark 顺序，避免结果依赖数据源的提交顺序。
    final ordered = _hasGlobalTransforms ? marks.where(affected.contains) : affected;
    final postMarks = <Mark>[];
    for (final mark in ordered) {
      final ranges = batch.ranges[mark];
      _fillAttrs(mark, ranges, scales?.changedKeys ?? const {});
      if (ranges == null) {
        batch.rebuild.add(mark);
        batch.postPatches.remove(mark);
      }
      if (ranges == null || batch.postPatches.containsKey(mark)) postMarks.add(mark);
      if (ranges != null && scales?.scaleChangedFor(mark) == true) {
        // 节点行序未变，按索引刷新并使旧布局任务失效，避免按 ID 重建索引。
        batch.ranges[mark] = [IntRange(0, _encodedFrames[mark]!.datumList.length)];
      }
    }

    if (postMarks.isEmpty) return null;
    return scalePipeline.applyTransformsPost(context, postMarks, _dataFrameMap, patches: batch.postPatches);
  }

  void _publishUpdates(_UpdateBatch batch) {
    final rebuild = batch.rebuild;
    rebuild.addAll(_deferredFilterRefreshMarks.where(_markIndices.containsKey));
    _deferredFilterRefreshMarks.clear();
    for (final mark in rebuild) {
      batch.ranges.remove(mark);
    }
    if (batch.ranges.isNotEmpty) {
      batch.ranges.forEach((mark, ranges) {
        _syncRenderFrame(mark);
        markElementStore.patchRanges(context, mark, ranges, _renderDataFrameMap);
      });
    }
    if (rebuild.isNotEmpty) {
      rebuild.forEach(_syncRenderFrame);
      markElementStore.fullBuild(context, rebuild, _renderDataFrameMap);
    }
    _requestLayoutForMarks(batch.ranges.keys.followedBy(rebuild));
  }

  /// 将普通 DataProvider 的提交事件转换为调度器脏标记
  void _handleDataEvent(DataCommit event) {
    if (isDisposed) {
      return;
    }
    final marks = providerManager.marksOf(event.bucket);
    if (marks == null || marks.isEmpty) return;
    if (event.hasStructuralChange) {
      for (final mark in marks) {
        _updateScheduler.markMarkDirty(mark, reason: DirtyReason.structural);
      }
      _updateScheduler.scheduleFlush();
      return;
    }
    for (final range in event.dirtyRanges) {
      for (final mark in marks) {
        _updateScheduler.markMarkDirty(mark, range: range, reason: DirtyReason.rangePatch);
      }
    }

    _updateScheduler.scheduleFlush();
  }

  /// Composition 数据变化可能改变运行时 Mark 和 Coord 集合
  ///
  /// 通过微任务合并高频提交，并在共享数据源时覆盖同一提交产生的普通脏标记
  void _handleCompositionDataEvent(DataCommit event) {
    // 同步连续 batch 会向异步 Stream 排入多个提交，全量计算只需最后一版
    if (isDisposed || event.version < event.bucket.lastCommitVersion) {
      return;
    }

    _compositionFullComputePending = true;
    if (_compositionFullComputeScheduled) {
      return;
    }
    _compositionFullComputeScheduled = true;
    scheduleMicrotask(_runCoalescedCompositionCompute);
  }

  void _runCoalescedCompositionCompute() {
    _compositionFullComputeScheduled = false;
    if (isDisposed || !_compositionFullComputePending) {
      return;
    }
    unawaited(
      _updateScheduler.run((token) async {
        while (_isActive(token) && _compositionFullComputePending) {
          await _fullCompute(token);
        }
      }),
    );
  }

  /// 统一记录数据管线中的异步错误
  void _reportError(String message, Object error, StackTrace stackTrace) {
    developer.log(message, name: 'DataManager', error: error, stackTrace: stackTrace);
  }

  // ---------------------------------------------------------------------------
  // 运行时过滤
  // ---------------------------------------------------------------------------

  /// 消费过滤 Action 并在数据更新完成后派发对应事件
  HandleResult _handleFilterAction(Context c, ChartAction action) {
    if (isDisposed) {
      return HandleResult.continuance;
    }
    if (action is SetFilterAction) {
      _setRuntimeFilter(action);
      c.dispatchEvent(SetFilterEvent(filterId: action.filterId, marks: action.marks, source: action.source));
      return HandleResult.stopped;
    }
    if (action is ClearFilterAction) {
      _clearRuntimeFilter(action.filterId);
      c.dispatchEvent(ClearFilter(filterId: action.filterId, source: action.source));
      return HandleResult.stopped;
    }
    return HandleResult.continuance;
  }

  void _setRuntimeFilter(SetFilterAction action) {
    if (action.marks.isEmpty) return _clearRuntimeFilter(action.filterId);
    final old = _runtimeFilters[action.filterId];
    final next = _FilterSnap(action.marks, action.filter, action.relayout);
    _runtimeFilters[action.filterId] = next;
    _rebuildMarkFilterIndex();
    _filterChanged(old == null ? next.marks : old.marks.union(next.marks), next.relayout || old?.relayout == true);
  }

  void _clearRuntimeFilter(Object filterId) {
    final old = _runtimeFilters.remove(filterId);
    if (old == null) return;
    _rebuildMarkFilterIndex();
    _filterChanged(old.marks, old.relayout);
  }

  void _filterChanged(Iterable<Mark> marks, bool relayout) {
    if (!relayout) return _refreshFilteredMarks(marks);
    for (final mark in marks) {
      _updateScheduler.markMarkDirty(mark, reason: DirtyReason.structural);
    }
    _updateScheduler.scheduleFlush();
  }

  void _rebuildMarkFilterIndex() {
    _markFilterIndex.clear();
    _relayoutFilters.clear();
    for (final entry in _runtimeFilters.values) {
      final index = entry.relayout ? _relayoutFilters : _markFilterIndex;
      for (final mark in entry.marks) {
        (index[mark] ??= <DatumTester>[]).add(entry.filter);
      }
    }
  }

  /// 只重建过滤条件实际影响的渲染数据和节点
  void _refreshFilteredMarks(Iterable<Mark> marks) {
    if (isDisposed) {
      return;
    }
    if (_hasUncommittedFrames) {
      _deferredFilterRefreshMarks.addAll(marks);
      return;
    }
    final changed = <Mark>[];
    for (final mark in marks) {
      final old = _renderDataFrameMap[mark];
      _syncRenderFrame(mark);
      if (!identical(old, _renderDataFrameMap[mark])) changed.add(mark);
    }
    if (changed.isEmpty) return;
    markElementStore.fullBuild(context, changed, _renderDataFrameMap);
    _requestLayoutForMarks(changed);
  }

  /// 根据当前全部过滤器同步指定 Mark 的渲染 DataFrame
  /// 无过滤器或全部 Datum 均通过时直接复用完整 DataFrame（零分配）
  void _syncRenderFrame(Mark mark) {
    final frame = _dataFrameMap[mark];
    if (frame == null) {
      _renderDataFrameMap.remove(mark);
      return;
    }
    final filters = _markFilterIndex[mark];
    if (filters == null || filters.isEmpty) {
      _renderDataFrameMap[mark] = frame;
      return;
    }
    final source = frame.datumList;
    List<Datum>? filtered;
    for (var i = 0; i < source.length; i++) {
      final datum = source[i];
      var matched = true;
      for (var f = 0; f < filters.length; f++) {
        if (!filters[f](context, mark, datum)) {
          matched = false;
          break;
        }
      }
      if (matched) {
        filtered?.add(datum);
      } else {
        filtered ??= source.sublist(0, i);
      }
    }
    _renderDataFrameMap[mark] = filtered == null ? frame : frame.copyWith(filtered);
  }

  @override
  void dispose() {
    if (isDisposed) return;
    _compositionFullComputePending = false;
    _compositionFullComputeScheduled = false;
    _hasUncommittedFrames = false;
    _deferredFilterRefreshMarks.clear();
    _failedFetchMarks.clear();
    _markIndices.clear();
    _encodedFrames.clear();
    _dataFrameMap.clear();
    _renderDataFrameMap.clear();
    _runtimeFilters.clear();
    _markFilterIndex.clear();
    _relayoutFilters.clear();
    super.dispose();
  }

  /// 校验 DataManager 状态和 Context 生命周期 token
  bool _isActive(Object token) => !isDisposed && context.isLifecycleTokenActive(token);
}

/// 单轮刷新中，局部填充属性与重建渲染节点可以同时发生（例如启用了过滤）。
final class _UpdateBatch {
  final affected = UniqueList<Mark>();
  final ranges = <Mark, List<IntRange>>{};
  final rebuild = <Mark>{};
  final postPatches = <Mark, List<Datum>>{};
  // null 表示有结构变化或自定义通道，需按 Mark 重新收集候选比例尺。
  Set<String>? dirtyKeys = {};
  bool legendChanged = false;
}

final class _FilterSnap {
  final Set<Mark> marks;
  final DatumTester filter;

  final bool relayout;

  _FilterSnap(Set<Mark> marks, this.filter, this.relayout) : marks = Set.of(marks);
}
