import 'dart:async';
import 'dart:collection';
import 'dart:developer' as developer;

import 'package:graviz/graviz.dart';

/// 运行时过滤条件
/// 返回 true 表示当前 Datum 可以进入渲染数据帧
typedef DatumTester = bool Function(Context context, Mark mark, Datum datum);

/// 图表运行时的数据计算与更新中枢
///
/// 该类负责连接 DataProvider、Encoder、Scale、Legend、MarkTransform 和 MarkStore
/// 完整数据始终保存在 [_dataFrameMap] 中
/// 交互过滤后的可见数据保存在 [_renderDataFrameMap] 中
/// 这种分层保证过滤不会改变比例尺定义 图例集合和静态变换结果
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

  /// 每个 Mark 对应的完整计算结果
  /// 比例尺 图例和运行时过滤的原始输入都来自该 Map
  final Map<Mark, DataFrame> _dataFrameMap = {};

  /// 每个 Mark 对应的可渲染数据结果
  /// 没有过滤条件时直接复用完整 DataFrame
  /// 有过滤条件时只替换 DataFrame 中的 Datum 列表
  final Map<Mark, DataFrame> _renderDataFrameMap = {};

  late final UnmodifiableMapView<Mark, DataFrame> _markDataMapView = UnmodifiableMapView(_renderDataFrameMap);

  /// 按 filterId 保存的运行时过滤条件
  /// 同一个 Mark 上的多个过滤条件按照 AND 关系组合
  final Map<Object, _RuntimeFilter> _runtimeFilters = {};

  /// 按 Mark 预聚合的过滤器索引，避免每次渲染帧同步重复扫描全部过滤器
  final Map<Mark, List<DatumTester>> _markFilterIndex = {};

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
  late final compositionProviderManager = DataProviderManager(onCommit: _handleCompositionDataEvent, onError: _reportError);

  /// 合并同一调度周期内的数据变更并串行执行刷新任务
  /// token 用于识别已过期的异步计算
  /// Context 销毁后旧任务不能再提交结果
  late final _updateScheduler = UpdateScheduler(
    context: context,
    isDisposed: () => isDisposed,
    isActive: _isActive,
    onError: _reportError,
    onFlush: _flushPendingUpdates,
    onFlushUntil: _flushPendingUpdatesUntil,
  );

  DataManager(this.context, [ChartOption? _]) {
    /// 添加当前管理的可销毁对象到队列，以便 dispose 时同步销毁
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

  /// 通过 UpdateScheduler 执行一次完整数据计算
  /// 所有异步阶段都处于同一个生命周期 token 下
  FutureOr<void> fullCompute() async {
    await _updateScheduler.run(_fullCompute);
  }

  /// 执行完整数据管线
  /// 固定顺序为
  /// 1 同步 Composition 运行时与 Encoder
  /// 2 同步 Provider 并收集数据帧
  /// 3 Scale 构建与前置 Transform
  /// 4 图例同步
  /// 5 属性填充与 PostScaled Transform
  /// 6 渲染帧同步、节点构建和布局请求
  FutureOr<void> _fullCompute(Object token) async {
    // 全量计算覆盖此前尚未处理的局部更新与待合并的 Composition 刷新
    _compositionFullComputePending = false;
    final snapshotVersion = _updateScheduler.beginFlushSnapshot();
    _updateScheduler.clearPending();

    // 同步 Composition 源数据并生成最终运行时 Mark 和 Coord（内部已同步 Encoder）
    await _prepareRuntime(token);
    if (!_isActive(token)) {
      return;
    }
    final marks = context.marks;

    // 同步每个 Mark 的 DataProvider 并监听后续数据变化
    await providerManager.sync(marks);
    if (!_isActive(token)) {
      return;
    }

    final activeMarkSet = Set<Mark>.identity()..addAll(marks);
    final attrMarks = UniqueList<Mark>();
    _hasUncommittedFrames = true;
    try {
      // 为全部 Mark 构建完整 DataFrame
      final collectResult = _collectData(marks, token);
      if (collectResult is Future<UniqueList<Mark>>) {
        await collectResult;
      }
      if (!_isActive(token)) {
        return;
      }

      // 完整 DataFrame 的领域值用于构建比例尺
      final scaleResult = scalePipeline.fullBuild(context, marks);
      if (!_isActive(token)) {
        return;
      }

      // 比例尺调整型 Transform 可能扩展受影响的 Mark 集合
      final transformedScaleMarks = scalePipeline.applyTransformsBefore(context, marks, _dataFrameMap);

      // 始终包含全部活动 Mark（避免无 Channel 的 Mark 在 scaleResult != null 时被遗漏）
      attrMarks.addAll(marks);
      if (scaleResult != null) {
        for (final mark in scaleResult.affectedMarks) {
          if (activeMarkSet.contains(mark)) {
            attrMarks.add(mark);
          }
        }
      }
      for (final mark in transformedScaleMarks) {
        if (activeMarkSet.contains(mark)) {
          attrMarks.add(mark);
        }
      }

      // 图例必须读取完整数据
      // 如果使用渲染数据则取消选择的图例项会从图例中消失
      legendManager.syncLegends(context, marks, _dataFrameMap);
      if (!_isActive(token)) {
        return;
      }

      // 缩放后的属性先写入 Datum
      // PostScaled Transform 完成后才派生可渲染数据帧
      _fillMarkAttrs(context, attrMarks);
      final postResult = scalePipeline.applyTransformsPost(context, attrMarks, _dataFrameMap);
      final postMarks = postResult is Future<UniqueList<Mark>> ? await postResult : postResult;
      if (!_isActive(token)) {
        return;
      }
      for (final mark in postMarks) {
        if (activeMarkSet.contains(mark)) {
          attrMarks.add(mark);
        }
      }
    } finally {
      _hasUncommittedFrames = false;
    }

    if (!_isActive(token)) {
      return;
    }

    if (_deferredFilterRefreshMarks.isNotEmpty) {
      for (final mark in _deferredFilterRefreshMarks) {
        if (activeMarkSet.contains(mark)) {
          attrMarks.add(mark);
        }
      }
      _deferredFilterRefreshMarks.clear();
    }

    _syncRenderFrames(attrMarks);
    markElementStore.fullBuild(context, attrMarks, _renderDataFrameMap);
    if (context.viewManager.rootView != null) {
      context.viewManager.buildViewTree(context, option);
    }
    _requestLayoutForMarks(attrMarks);
    _updateScheduler.markFlushed(snapshotVersion);
  }

  /// 同步 Composition 数据并重建运行时 Mark 与 Coord 映射
  /// Facet 和 Repeat 可能根据源数据动态复制 Mark
  /// 因此普通 Mark 的数据收集必须等待该阶段完成
  FutureOr<void> _prepareRuntime(Object token) async {
    final currentOption = option;
    final sourceMarks = currentOption.marks;
    final composition = currentOption.composition;
    final compositionMarks = switch (composition) {
      FacetRect() || FacetCircle() => sourceMarks,
      RepeatMatrix() => composition.marks,
      _ => const <Mark>[],
    };
    await compositionProviderManager.sync(compositionMarks);
    if (!_isActive(token)) {
      return;
    }
    context.rebuildCompositionRuntime();
  }

  // ---------------------------------------------------------------------------
  // 数据收集 & Diff
  // ---------------------------------------------------------------------------

  /// 同步当前 Mark 集合并收集构建每个 Mark 的完整 DataFrame
  /// 返回实际新增 删除或内容变化的 Mark
  FutureOr<UniqueList<Mark>> _collectData(List<Mark> newMarks, Object token) {
    final dirtyMarkList = UniqueList<Mark>();
    final markDiff = Diff.diffData(_dataFrameMap.keys, newMarks);

    if (markDiff.removeSet.isNotEmpty) {
      final activeChannels = Set<Channel>.identity();
      for (final mark in newMarks) {
        final channelSet = _channelsOf(mark);
        if (channelSet != null) {
          activeChannels.addAll(channelSet.channelList);
        }
      }

      // 同时清理完整数据 渲染数据 节点存储和运行时过滤器中的已移除 Mark
      for (final mark in markDiff.removeSet) {
        final removedChannelSet = context.encodeManager.remove(mark);
        _dataFrameMap.remove(mark);
        _renderDataFrameMap.remove(mark);
        markElementStore.remove(mark);

        if (removedChannelSet != null) {
          for (final channel in removedChannelSet.channelList) {
            if (!activeChannels.contains(channel)) {
              channel.dispose();
            }
          }
        }
        dirtyMarkList.add(mark);
      }
      _removeMarksFromFilters(markDiff.removeSet);
    }

    final targets = <(Mark, int)>[
      for (var i = 0; i < newMarks.length; i++) (newMarks[i], i),
    ];
    final fetched = _fetchMarksBatch(targets, token);
    if (fetched is Future<List<_FetchResult>?>) {
      return fetched.then((resultList) {
        if (resultList == null || !_isActive(token)) {
          return dirtyMarkList;
        }
        dirtyMarkList.addAll(_commitFetchedResults(resultList));
        return dirtyMarkList;
      });
    }
    if (fetched == null || !_isActive(token)) {
      return dirtyMarkList;
    }
    dirtyMarkList.addAll(_commitFetchedResults(fetched));
    return dirtyMarkList;
  }

  /// 返回指定 Mark 当前对应的 Channel 集合
  ChannelSet? _channelsOf(Mark mark) => context.encodeManager.channelSet(mark);

  /// 批量构建多个 Mark 的 DataFrame：纯同步时零 Future 分配，存在异步时并行等待
  FutureOr<List<_FetchResult>?> _fetchMarksBatch(List<(Mark, int)> targets, Object token) {
    if (targets.isEmpty) {
      return const <_FetchResult>[];
    }
    if (!_isActive(token)) {
      return null;
    }

    final syncResults = List<_FetchResult?>.filled(targets.length, null);
    List<Future<void>>? pendingFutures;

    for (var i = 0; i < targets.length; i++) {
      final (mark, markIndex) = targets[i];
      final res = _fetchMarkData(mark, markIndex, token);
      if (res is Future<_FetchResult?>) {
        final slot = i;
        (pendingFutures ??= <Future<void>>[]).add(
          res.then((value) {
            syncResults[slot] = value;
          }),
        );
      } else {
        syncResults[i] = res;
      }
    }

    List<_FetchResult>? collectNonNull() {
      if (!_isActive(token)) {
        return null;
      }
      final results = <_FetchResult>[];
      for (final item in syncResults) {
        if (item != null) {
          results.add(item);
        }
      }
      return results;
    }

    if (pendingFutures == null) {
      return collectNonNull();
    }
    return Future.wait(pendingFutures).then((_) => collectNonNull());
  }

  /// 构建单个 Mark 的新 DataFrame 并保留旧帧用于 Diff
  ///
  /// 单个 Mark 失败不会阻断其他 Mark 的数据收集
  FutureOr<_FetchResult?> _fetchMarkData(Mark mark, int markIndex, Object token) {
    if (!_isActive(token)) return null;
    final oldFrame = _dataFrameMap[mark];
    try {
      final built = DataFrame.build(context, mark, markIndex);
      if (built is Future<DataFrame>) {
        return built.then<_FetchResult?>(
          (newFrame) {
            if (!_isActive(token)) return null;
            return _FetchResult(mark: mark, oldFrame: oldFrame, newFrame: newFrame);
          },
          onError: (Object e, StackTrace stack) {
            _reportError('Error fetching data for Mark($mark)', e, stack);
            return null;
          },
        );
      }
      if (!_isActive(token)) return null;
      return _FetchResult(mark: mark, oldFrame: oldFrame, newFrame: built);
    } catch (e, stack) {
      _reportError('Error fetching data for Mark($mark)', e, stack);
      return null;
    }
  }

  /// 提交取数结果并更新 Channel 的领域值跟踪器
  UniqueList<Mark> _commitFetchedResults(List<_FetchResult> results) {
    final dirtyList = UniqueList<Mark>();

    for (final result in results) {
      final oldList = result.oldFrame?.datumList;
      final diff = Diff.diffData(oldList, result.newFrame.datumList);
      _dataFrameMap[result.mark] = result.newFrame;
      final channelSet = _channelsOf(result.mark);
      if (channelSet != null) {
        for (final channel in channelSet.channelList) {
          channel.trackingDomainData(diff);
        }
      }

      // 数据源版本未变化时无需逐行深比较；版本变化即视为内容变化
      final contentChanged = result.oldFrame == null || result.oldFrame!.version != result.newFrame.version;
      if (diff.hasChange || contentChanged) {
        dirtyList.add(result.mark);
      }
    }
    return dirtyList;
  }

  // ---------------------------------------------------------------------------
  // 数据刷新与属性填充
  // ---------------------------------------------------------------------------

  /// 立即处理调度器中已经积累的所有数据更新
  /// 如果当前已有刷新任务则等待它完成后继续处理剩余版本
  FutureOr<void> flushNow() async {
    if (_checkDisposed()) return;
    await _updateScheduler.flushNow();
  }

  /// 为指定 Mark 全部 Datum 填充 Scale 后属性
  void _fillMarkAttrs(Context context, Iterable<Mark> marks) {
    if (_checkDisposed()) return;
    for (final mark in marks) {
      final markList = _dataFrameMap[mark]?.datumList;
      if (markList == null || markList.isEmpty) continue;

      final channelList = _channelsOf(mark)?.channelList;
      if (channelList == null || channelList.isEmpty) continue;

      for (final channel in channelList) {
        channel.fillDatumAttr(context, mark, markList);
      }
    }
  }

  /// 判断指定 Mark 是否满足局部节点 patch 的前置条件
  ///
  /// 运行时过滤、MarkTransform、Radar 坐标行展开都会破坏原始索引与渲染索引的 1:1 映射
  /// Channel 也必须全部支持按区间填充
  bool _canUseRangePatch(Mark mark) {
    if (_hasRuntimeFilter(mark)) {
      return false;
    }
    if (mark.transforms.isNotEmpty) {
      return false;
    }
    if (context.compositionRuntime.markCoordMap[mark] is Radar) {
      return false;
    }
    final channels = _channelsOf(mark)?.channelList;
    if (channels == null || channels.isEmpty) {
      return false;
    }
    for (final channel in channels) {
      if (channel is! RangeFillChannel) {
        return false;
      }
    }
    return true;
  }

  /// 通知指定 MarkView 以数据变化原因重新布局
  void _requestLayoutForMarks(Iterable<Mark> marks) {
    for (final mark in marks) {
      final view = context.viewManager.markViewMap[mark];
      if (view == null) {
        continue;
      }
      view.requestLayout(LayoutReason.dataChange);
    }
  }

  /// 只填充指定数据区间中的 Datum 属性
  void _fillMarkAttrsRanges(Context context, Mark mark, List<IntRange> ranges) {
    if (_checkDisposed()) return;
    final markList = _dataFrameMap[mark]?.datumList;
    if (markList == null || markList.isEmpty || ranges.isEmpty) {
      return;
    }
    final channelList = _channelsOf(mark)?.channelList;
    if (channelList == null || channelList.isEmpty) {
      return;
    }
    for (final channel in channelList) {
      if (channel is RangeFillChannel) {
        (channel as RangeFillChannel).fillDatumAttrRanges(context, mark, markList, ranges);
      } else {
        channel.fillDatumAttr(context, mark, markList);
      }
    }
  }

  /// 尝试对单个 Mark 执行 O(k) 区间增量构建与域值跟踪
  /// 返回 null 表示无法走局部增量路径，需回退全量取数
  ({bool changed, bool seriesChanged, bool preSynced})? _tryRangePatchMark(
    Mark mark,
    int markIndex,
    List<IntRange> mergedRanges,
  ) {
    final oldFrame = _dataFrameMap[mark];
    if (oldFrame == null || !_canUseRangePatch(mark)) {
      return null;
    }
    try {
      final patch = DataFrame.tryPatchRanges(context, mark, markIndex, oldFrame, mergedRanges);
      if (patch == null) {
        return null;
      }
      final preSynced = markElementStore.isSyncedWithFrame(mark, oldFrame);
      var seriesChanged = false;
      for (var i = 0; i < patch.oldRangeDatums.length; i++) {
        if (patch.oldRangeDatums[i].pickSeriesValue() != patch.newRangeDatums[i].pickSeriesValue()) {
          seriesChanged = true;
          break;
        }
      }

      final diff = Diff.diffData(patch.oldRangeDatums, patch.newRangeDatums);
      _dataFrameMap[mark] = patch.frame;
      final channelSet = _channelsOf(mark);
      if (channelSet != null) {
        for (final channel in channelSet.channelList) {
          channel.trackingDomainData(diff);
        }
      }

      final contentChanged = oldFrame.version != patch.frame.version;
      return (changed: diff.hasChange || contentChanged, seriesChanged: seriesChanged, preSynced: preSynced);
    } catch (e, stack) {
      _reportError('Error patching data for Mark($mark)', e, stack);
      return (changed: false, seriesChanged: false, preSynced: false);
    }
  }

  /// 处理调度器当前积累的全部版本
  FutureOr<void> _flushPendingUpdates(Object token) async {
    await _flushPendingUpdatesUntil(token, null);
  }

  /// 持续刷新数据直到指定版本已经提交
  ///
  /// 每轮先获取脏状态快照并清空 pending，并在单趟管线中统一处理全量脏与区间脏 Mark
  FutureOr<void> _flushPendingUpdatesUntil(Object token, int? targetVersion) async {
    if (!_updateScheduler.hasPending) return;
    try {
      while (_isActive(token) && _updateScheduler.shouldFlushUntil(targetVersion)) {
        final snapshotVersion = _updateScheduler.beginFlushSnapshot();
        final snapshot = Map<Mark, MarkDirtyState>.from(_updateScheduler.pendingMarkDirtyMap);
        _updateScheduler.clearPending();

        final marks = context.marks;
        final markIndexMap = <Mark, int>{for (var i = 0; i < marks.length; i++) marks[i]: i};

        final fullFetchTargets = <(Mark, int)>[];
        final rangeCandidates = <Mark, List<IntRange>>{};
        snapshot.forEach((mark, state) {
          final markIndex = markIndexMap[mark];
          if (markIndex == null) return;
          if (state.fullDirty) {
            fullFetchTargets.add((mark, markIndex));
          } else if (state.ranges.isNotEmpty) {
            rangeCandidates[mark] = Range.mergeRanges(state.ranges);
          }
        });

        if (fullFetchTargets.isEmpty && rangeCandidates.isEmpty) {
          _flushDeferredFilterRefresh(markIndexMap);
          _updateScheduler.markFlushed(snapshotVersion);
          continue;
        }

        final rangePatchMarks = <Mark, List<IntRange>>{};
        final fullAttrMarks = UniqueList<Mark>();
        var hasDirtyMarks = false;

        _hasUncommittedFrames = true;
        try {
          final dirtyMarks = UniqueList<Mark>();
          final patchedMarks = <Mark, List<IntRange>>{};
          final patchedPreSynced = Set<Mark>.identity();
          var needsLegendSync = fullFetchTargets.isNotEmpty;

          rangeCandidates.forEach((mark, mergedRanges) {
            final markIndex = markIndexMap[mark]!;
            final patchOutcome = _tryRangePatchMark(mark, markIndex, mergedRanges);
            if (patchOutcome == null) {
              fullFetchTargets.add((mark, markIndex));
              needsLegendSync = true;
              return;
            }
            if (patchOutcome.seriesChanged) {
              needsLegendSync = true;
            }
            if (patchOutcome.changed) {
              dirtyMarks.add(mark);
              patchedMarks[mark] = mergedRanges;
              if (patchOutcome.preSynced) {
                patchedPreSynced.add(mark);
              }
            }
          });

          if (fullFetchTargets.isNotEmpty) {
            final fetched = _fetchMarksBatch(fullFetchTargets, token);
            final fetchedResults = fetched is Future<List<_FetchResult>?> ? await fetched : fetched;
            if (fetchedResults == null || !_isActive(token)) return;
            dirtyMarks.addAll(_commitFetchedResults(fetchedResults));
          }

          if (dirtyMarks.isNotEmpty) {
            hasDirtyMarks = true;
            final scaleResult = scalePipeline.incrementalBuild(context, marks, dirtyMarks);
            final transformedScaleMarks = scalePipeline.applyTransformsBefore(context, dirtyMarks, _dataFrameMap);

            final scaleChanged =
                (scaleResult != null && scaleResult.changedScaleMarks.isNotEmpty) || transformedScaleMarks.isNotEmpty;
            if (needsLegendSync || scaleChanged) {
              legendManager.syncLegends(context, marks, _dataFrameMap);
              if (!_isActive(token)) return;
            }

            // 始终包含 dirtyMarks，防止无 Channel 的 Mark 在 scaleResult != null 时被遗漏
            final affectedMarks = UniqueList<Mark>()..addAll(dirtyMarks);
            if (scaleResult != null) {
              for (final mark in scaleResult.affectedMarks) {
                if (markIndexMap.containsKey(mark)) {
                  affectedMarks.add(mark);
                }
              }
            }
            for (final mark in transformedScaleMarks) {
              if (markIndexMap.containsKey(mark)) {
                affectedMarks.add(mark);
              }
            }

            for (final mark in affectedMarks) {
              final ranges = patchedMarks[mark];
              final canRangePatch =
                  ranges != null &&
                  ranges.isNotEmpty &&
                  (scaleResult == null || !scaleResult.scaleChangedFor(mark)) &&
                  !transformedScaleMarks.contains(mark) &&
                  _canUseRangePatch(mark) &&
                  (patchedPreSynced.contains(mark) ||
                      markElementStore.isRangePatchIdentitySafe(mark, ranges, _dataFrameMap, rangesMerged: true));
              if (canRangePatch) {
                rangePatchMarks[mark] = ranges;
              } else {
                fullAttrMarks.add(mark);
              }
            }

            rangePatchMarks.forEach((mark, ranges) {
              _fillMarkAttrsRanges(context, mark, ranges);
            });

            if (fullAttrMarks.isNotEmpty) {
              _fillMarkAttrs(context, fullAttrMarks);
              final postResult = scalePipeline.applyTransformsPost(context, fullAttrMarks, _dataFrameMap);
              final postMarks = postResult is Future<UniqueList<Mark>> ? await postResult : postResult;
              if (!_isActive(token)) return;
              for (final mark in postMarks) {
                if (!markIndexMap.containsKey(mark)) continue;
                rangePatchMarks.remove(mark);
                fullAttrMarks.add(mark);
              }
            }
          }
        } finally {
          _hasUncommittedFrames = false;
        }

        if (!_isActive(token)) return;

        if (_deferredFilterRefreshMarks.isNotEmpty) {
          for (final mark in _deferredFilterRefreshMarks) {
            if (!markIndexMap.containsKey(mark)) continue;
            rangePatchMarks.remove(mark);
            fullAttrMarks.add(mark);
          }
          _deferredFilterRefreshMarks.clear();
        }

        if (hasDirtyMarks || fullAttrMarks.isNotEmpty) {
          final relayoutMarks = UniqueList<Mark>();
          if (rangePatchMarks.isNotEmpty) {
            _syncRenderFrames(rangePatchMarks.keys);
            rangePatchMarks.forEach((mark, ranges) {
              markElementStore.patchRanges(context, mark, ranges, _renderDataFrameMap);
              relayoutMarks.add(mark);
            });
          }
          if (fullAttrMarks.isNotEmpty) {
            _syncRenderFrames(fullAttrMarks);
            markElementStore.fullBuild(context, fullAttrMarks, _renderDataFrameMap);
            relayoutMarks.addAll(fullAttrMarks);
          }
          _requestLayoutForMarks(relayoutMarks);
        }

        // 只有本轮全部阶段成功后才推进已完成版本
        _updateScheduler.markFlushed(snapshotVersion);
      }
    } catch (e, stack) {
      _reportError('Error flushing pending updates', e, stack);
    }
  }

  /// 将普通 DataProvider 的提交事件转换为调度器脏标记
  void _handleDataEvent(DataCommit event) {
    if (isDisposed) {
      return;
    }
    final marks = providerManager.marksOf(event.bucket);
    if (marks == null || marks.isEmpty) return;
    if (event.fullRebuild || event.hasStructuralChange) {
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
    if (isDisposed) {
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
          _compositionFullComputePending = false;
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

  /// 新增或替换一个运行时过滤条件
  void _setRuntimeFilter(SetFilterAction action) {
    final old = _runtimeFilters[action.filterId];
    final affectedMarks = Set<Mark>.identity();
    if (old != null) {
      affectedMarks.addAll(old.marks);
    }
    affectedMarks.addAll(action.marks);

    if (action.marks.isEmpty) {
      _runtimeFilters.remove(action.filterId);
    } else {
      _runtimeFilters[action.filterId] = _RuntimeFilter(marks: action.marks, filter: action.filter);
    }
    _rebuildMarkFilterIndex();
    _refreshFilteredMarks(affectedMarks);
  }

  /// 移除指定过滤条件并恢复它曾经影响的 Mark
  void _clearRuntimeFilter(Object filterId) {
    final old = _runtimeFilters.remove(filterId);
    if (old == null) {
      return;
    }
    _rebuildMarkFilterIndex();
    _refreshFilteredMarks(old.marks);
  }

  /// 清理已移除 Mark 在运行时过滤器中的残留引用
  void _removeMarksFromFilters(Iterable<Mark> removedMarks) {
    if (_runtimeFilters.isEmpty) return;
    final removedSet = Set<Mark>.identity()..addAll(removedMarks);
    var changed = false;
    final emptyIds = <Object>[];
    final updates = <Object, _RuntimeFilter>{};

    _runtimeFilters.forEach((id, entry) {
      var hits = false;
      for (final mark in entry.marks) {
        if (removedSet.contains(mark)) {
          hits = true;
          break;
        }
      }
      if (!hits) return;
      changed = true;
      final remaining = Set<Mark>.identity();
      for (final mark in entry.marks) {
        if (!removedSet.contains(mark)) {
          remaining.add(mark);
        }
      }
      if (remaining.isEmpty) {
        emptyIds.add(id);
      } else {
        updates[id] = _RuntimeFilter(marks: Set.unmodifiable(remaining), filter: entry.filter);
      }
    });

    if (!changed) return;
    for (final id in emptyIds) {
      _runtimeFilters.remove(id);
    }
    _runtimeFilters.addAll(updates);
    _rebuildMarkFilterIndex();
  }

  void _rebuildMarkFilterIndex() {
    _markFilterIndex.clear();
    for (final entry in _runtimeFilters.values) {
      for (final mark in entry.marks) {
        (_markFilterIndex[mark] ??= <DatumTester>[]).add(entry.filter);
      }
    }
  }

  void _flushDeferredFilterRefresh(Map<Mark, int> markIndexMap) {
    if (_deferredFilterRefreshMarks.isEmpty) return;
    final pending = <Mark>[];
    for (final mark in _deferredFilterRefreshMarks) {
      if (markIndexMap.containsKey(mark)) {
        pending.add(mark);
      }
    }
    _deferredFilterRefreshMarks.clear();
    if (pending.isNotEmpty) {
      _refreshFilteredMarks(pending);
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
    final affectedMarks = UniqueList<Mark>();
    for (final mark in marks) {
      if (_dataFrameMap.containsKey(mark)) {
        affectedMarks.add(mark);
      }
    }
    if (affectedMarks.isEmpty) {
      return;
    }
    _syncRenderFrames(affectedMarks);
    markElementStore.fullBuild(context, affectedMarks, _renderDataFrameMap);
    _requestLayoutForMarks(affectedMarks);
  }

  /// 根据当前全部过滤器同步指定 Mark 的渲染 DataFrame
  /// 无过滤器或全部 Datum 均通过时直接复用完整 DataFrame（零分配）
  void _syncRenderFrames(Iterable<Mark> marks) {
    for (final mark in marks) {
      final frame = _dataFrameMap[mark];
      if (frame == null) {
        _renderDataFrameMap.remove(mark);
        continue;
      }
      final filters = _markFilterIndex[mark];
      if (filters == null || filters.isEmpty) {
        _renderDataFrameMap[mark] = frame;
        continue;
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
  }

  /// 判断是否至少有一个过滤器作用于指定 Mark
  bool _hasRuntimeFilter(Mark mark) => _markFilterIndex.containsKey(mark);

  @override
  void dispose() {
    if (isDisposed) return;
    _compositionFullComputePending = false;
    _compositionFullComputeScheduled = false;
    _hasUncommittedFrames = false;
    _deferredFilterRefreshMarks.clear();
    _dataFrameMap.clear();
    _renderDataFrameMap.clear();
    _runtimeFilters.clear();
    _markFilterIndex.clear();
    super.dispose();
  }

  bool _checkDisposed() {
    if (isDisposed) {
      logW('DataManager has been disposed');
      return true;
    }
    return false;
  }

  /// 校验 DataManager 状态和 Context 生命周期 token
  bool _isActive(Object token) => !isDisposed && context.isLifecycleTokenActive(token);
}

/// DataManager 内部保存的单个过滤器快照
final class _RuntimeFilter {
  /// 该过滤器作用的 Mark 集合
  final Set<Mark> marks;

  /// 对单个 Datum 执行的过滤判断
  final DatumTester filter;

  const _RuntimeFilter({required this.marks, required this.filter});
}

/// 单个 Mark 一次取数产生的新旧数据帧
final class _FetchResult {
  final Mark mark;
  final DataFrame? oldFrame;
  final DataFrame newFrame;

  const _FetchResult({required this.mark, required this.oldFrame, required this.newFrame});
}
