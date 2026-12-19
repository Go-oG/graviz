import 'package:flutter/foundation.dart' show internal, listEquals, mapEquals;
import 'package:graviz/graviz.dart';

/// 管理编码器绑定与比例尺之间的映射
/// 支持共享比例尺的全量构建、增量更新和变化通知
final class ScaleManager extends BroadcastObs<ScaleChangeEvent> {
  // 视口范围只替换位置比例尺的输入，不修改通道追踪的完整数据域。
  final _viewportDomains = <Object, Map<String, (double, double)>>{};

  @internal
  Set<String> updateViewportDomains(Object owner, Map<String, (double, double)> next) {
    final previous = _viewportDomains[owner] ?? const {};
    if (next.isEmpty) {
      _viewportDomains.remove(owner);
    } else {
      _viewportDomains[owner] = next;
    }
    return {...previous.keys, ...next.keys}..removeWhere((key) => previous[key] == next[key]);
  }

  @internal
  Iterable<Mark> marksForScale(String key) => _keyMarkMap[key] ?? const <Mark>{};

  ///每个图形编码器绑定对应的比例尺键
  Map<ScaleBinding, String> _bindingKeyMap = {};

  /// 按比例尺键缓存当前构建结果
  final Map<String, Scale?> _scaleMap = {};

  // 只在用户编辑过的位置轴上，将显式数值范围作为最小范围。共享轴统一处理。
  final Set<String> _editedAxes = {};

  @internal
  void includeEditedValues(ScaleBinding? binding) {
    if (binding == null) return;
    final field = binding.encoder;
    if (field is! FieldEncoder) return;
    // 两个坐标系可以使用同一数据字段，同时各自拥有独立的比例尺。
    for (final entry in _bindingKeyMap.entries) {
      final other = entry.key;
      final encoder = other.encoder;
      if (encoder is FieldEncoder &&
          encoder.dim.isPosDim &&
          encoder.editKey == field.editKey &&
          identical(other.mark.dataProvider, binding.mark.dataProvider) &&
          _scaleMap[entry.value] is ContinuousScale<num, num>) {
        _editedAxes.add(entry.value);
      }
    }
  }

  @internal
  bool needsDomainExtension(ScaleBinding binding, ScaleSpec? spec, Iterable<Object> values) {
    if (_editedAxes.isEmpty) return false;
    final key = keyOf(binding);
    if (!_editedAxes.contains(key) || _viewportDomains.values.any((domains) => domains.containsKey(key))) return false;
    final bounds = spec?.domains;
    if (bounds != null && bounds.isNotEmpty) {
      final stats = InferUtil.inspectDomains(bounds);
      if (stats.finiteNumberCount > 0 &&
          values.whereType<num>().any((v) => v.isFinite && (v < stats.minNum || v > stats.maxNum))) {
        return true;
      }
    }
    // 数据回到显式范围后恢复原有语义，后续普通更新不再扩展轴。
    _editedAxes.remove(key);
    return false;
  }

  /// 记录每个比例尺键影响的图形集合
  Map<String, Set<Mark>> _keyMarkMap = {};
  Map<String, Set<ScaleBinding>> _keyBindings = {};

  ScaleManager() : super(lowToHigh: true);

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  /// 获取图形指定编码器当前使用的比例尺
  /// [encoder] 为空或绑定尚未构建时返回空值
  Scale? get(Mark mark, Encoder? encoder) {
    if (encoder == null) return null;
    return getBy(ScaleBinding(mark: mark, encoder: encoder));
  }

  /// 获取指定运行时绑定当前使用的比例尺
  Scale? getBy(ScaleBinding binding) {
    final key = _bindingKeyMap[binding];
    if (key == null) return null;
    return _scaleMap[key];
  }

  /// 用于 MarkTransform.transformScales 的后置覆写入口
  /// 多个绑定对应同一比例尺键时以最后一次覆写值为准
  /// 返回实际受变化影响的图形集合
  UniqueList<Mark> overrideScales(Map<ScaleBinding, Scale> overrides) {
    final changedMarks = UniqueList<Mark>();
    if (overrides.isEmpty) {
      return changedMarks;
    }

    final keyOverrides = <String, Scale>{};
    overrides.forEach((binding, scale) {
      final key = _bindingKeyMap[binding];
      if (key != null) {
        keyOverrides[key] = scale;
      }
    });
    if (keyOverrides.isEmpty) {
      return changedMarks;
    }

    for (final entry in keyOverrides.entries) {
      final key = entry.key;
      final newScale = entry.value;
      final oldScale = _scaleMap[key];
      if (_scaleEquals(oldScale, newScale)) {
        continue;
      }
      _scaleMap[key] = newScale;
      for (final binding in _keyBindings[key] ?? const <ScaleBinding>{}) {
        _notify(binding, key, oldScale, newScale);
      }
      changedMarks.addAll(_keyMarkMap[key] ?? const <Mark>{});
    }
    return changedMarks;
  }

  /// 获取指定绑定对应的比例尺键
  String? keyOf(ScaleBinding binding) => _bindingKeyMap[binding];

  /// 判断是否存在已构建的比例尺记录
  bool contains(ScaleBinding binding) {
    final key = keyOf(binding);
    return key != null && _scaleMap.containsKey(key);
  }

  /// 清空所有绑定关系和比例尺缓存
  void clear() {
    _editedAxes.clear();
    _viewportDomains.clear();
    _bindingKeyMap.clear();
    _scaleMap.clear();
    _keyMarkMap.clear();
    _keyBindings.clear();
  }

  /// 同步构建图形对应的比例尺并返回受影响范围
  /// [dirtyMarks] 为 null 时执行全量构建，否则只重建脏图形关联的比例尺组
  /// 没有需要重建的比例尺组时返回空值
  ScaleBuildResult? syncBuildScales(
    Context context,
    List<Mark> marks, {
    UniqueList<Mark>? dirtyMarks,
    Set<String>? dirtyKeys,
  }) {
    // 重建绑定关系前保留旧快照用于计算增量差异和发送变化通知
    final oldKeyMap = _bindingKeyMap;
    final oldKeyMarkMap = _keyMarkMap;
    final oldKeyBindingsMap = _keyBindings;

    _rebuildBindingKeyMap(context, marks);

    // 共享同一比例尺键的通道需要合并值域后统一构建
    final grouped = _groupChannelsByKey(context, marks);
    final newKeyMarkMap = _createKeyMarkMap(grouped);
    _editedAxes.removeWhere((key) => !newKeyMarkMap.containsKey(key));
    final sameBindings = mapEquals(oldKeyMap, _bindingKeyMap);
    _keyBindings = sameBindings ? oldKeyBindingsMap : _invertKeyMap(_bindingKeyMap);
    _keyMarkMap = newKeyMarkMap;

    // 新旧绑定都参与候选计算以覆盖新增、删除和换组场景
    final coordKeys = dirtyKeys != null && sameBindings
        ? dirtyKeys
        : _collectCandidateKeys(dirtyMarks: dirtyMarks, oldKeyMap: oldKeyMap, newKeyMap: _bindingKeyMap);

    if (coordKeys.isEmpty) {
      return null;
    }

    final affectedMarks = _collectAffectedMarks(coordKeys, oldKeyMarkMap, newKeyMarkMap);

    // 仅生成候选比例尺组的新状态，其余缓存保持不变
    final partialNextScaleMap = <String, Scale?>{};

    for (final key in coordKeys) {
      final refs = grouped[key] ?? const <_ScaleRef>[];
      if (refs.isEmpty) {
        partialNextScaleMap[key] = null;
        continue;
      }

      final merged = _mergeScaleValues(refs);

      final domain = _viewportDomains.isEmpty
          ? null
          : _viewportDomains.values.map((entry) => entry[key]).nonNulls.lastOrNull;
      final spec = domain == null
          ? merged.spec
          : (merged.spec ?? const ScaleSpec()).withDomains([domain.$1, domain.$2]);
      final scale = _buildGroupScale(
        context: context,
        refs: refs,
        mergedValues: merged.ranges,
        mergedType: merged.dataType,
        mergedSpec: spec,
      );
      partialNextScaleMap[key] = scale;
    }

    // 提交新状态并向新旧绑定广播真正发生的比例尺变化
    final changedKeys = _applyScaleDiff(
      candidateKeys: coordKeys,
      partialNextScaleMap: partialNextScaleMap,
      oldKeyBindingsMap: oldKeyBindingsMap,
      newKeyBindingsMap: _keyBindings,
    );

    return ScaleBuildResult(
      affectedMarks: affectedMarks,
      changedScaleMarks: _collectAffectedMarks(changedKeys, oldKeyMarkMap, newKeyMarkMap),
      changedKeys: changedKeys,
    );
  }

  /// 根据当前图形和编码器重新生成绑定到比例尺键的映射
  void _rebuildBindingKeyMap(Context context, List<Mark> marks) {
    final nextKeyMap = <ScaleBinding, String>{};
    for (final mark in marks) {
      final encoderList = mark.encoders;

      for (int i = 0; i < encoderList.length; i++) {
        final encoder = encoderList[i];
        final channel = context.encodeManager.getChannel(mark, encoder.dim);
        nextKeyMap[ScaleBinding(mark: mark, encoder: encoder)] = _createScaleKey(
          context: context,
          channel: channel,
          // 同轴端点共用一个位置通道，所有原始绑定都必须指向该通道选中的比例尺。
          encoder: channel?.encoder ?? encoder,
          encoderIndex: i,
          mark: mark,
        );
      }
    }
    _bindingKeyMap = nextKeyMap;
  }

  /// 按 比例尺键 归并 已经创建通道的绑定
  Map<String, List<_ScaleRef>> _groupChannelsByKey(Context context, List<Mark> marks) {
    final grouped = <String, List<_ScaleRef>>{};

    for (final mark in marks) {
      final channels = context.encodeManager.channelSet(mark)?.channelList;
      if (channels == null || channels.isEmpty) continue;

      for (final channel in channels) {
        final encoder = channel.encoder;
        final binding = ScaleBinding(mark: mark, encoder: encoder);
        final key = _bindingKeyMap[binding];
        if (key == null) continue;
        grouped.putIfAbsent(key, () => []).add(_ScaleRef(binding: binding, channel: channel));
      }
    }

    return grouped;
  }

  /// 创建比例尺键到受影响图形集合的反向索引
  Map<String, Set<Mark>> _createKeyMarkMap(Map<String, List<_ScaleRef>> grouped) {
    final result = <String, Set<Mark>>{};
    for (final entry in grouped.entries) {
      final set = <Mark>{};
      for (final ref in entry.value) {
        set.add(ref.mark);
      }
      result[entry.key] = set;
    }
    return result;
  }

  /// 合并共享比例尺组的值域、数据类型和配置
  /// 数据类型和比例尺配置均以组内首个有效值为准
  ({UniqueList<Object> ranges, DataType? dataType, ScaleSpec? spec}) _mergeScaleValues(List<_ScaleRef> refs) {
    final mergedValues = UniqueList<Object>();
    DataType? mergedType;
    ScaleSpec? mergedSpec;
    for (final ref in refs) {
      mergedSpec = ref.channel.scaleSpec;
      if (mergedSpec != null) break;
    }
    final type = mergedSpec?.type;
    final samples = type == ScaleType.quantile && mergedSpec!.domains.isEmpty ? <Object>[] : null;
    for (final ref in refs) {
      final channel = ref.channel;
      channel.useGroupScaleType(type);
      channel.visitsDomainValue(mergedValues.add);
      mergedType ??= channel.domainDataType();
      if (type == ScaleType.log) {
        final positive = channel.tracker.minPositive;
        if (positive != null) mergedValues.add(positive);
      } else if (samples != null) {
        channel.tracker.forEachSample(samples.add);
      }
    }
    if (samples != null && samples.isNotEmpty) {
      mergedSpec = mergedSpec!.withDomains(samples);
    }
    return (ranges: mergedValues, dataType: mergedType, spec: mergedSpec);
  }

  /// 使用组内首个通道创建合并后的比例尺
  /// 空帧可以使用显式值域。VisualChannel 的 ScaleInfer 必须有输入值才能推断类型。
  Scale? _buildGroupScale({
    required Context context,
    required List<_ScaleRef> refs,
    required UniqueList<Object> mergedValues,
    required DataType? mergedType,
    required ScaleSpec? mergedSpec,
  }) {
    if (refs.isEmpty) return null;

    final first = refs.first;
    final canBuild =
        mergedValues.isNotEmpty ||
        (mergedSpec?.domains.isNotEmpty ?? false) ||
        (first.channel is! VisualChannel && (mergedSpec?.ranges.isNotEmpty ?? false));
    if (!canBuild) {
      return null;
    }
    return first.channel.createScale(context, first.mark, mergedValues, mergedType, mergedSpec);
  }

  /// 收集本次需要重建的比例尺键
  /// 增量构建除脏图形外还包含新增和已删除绑定对应的键
  Set<String> _collectCandidateKeys({
    required UniqueList<Mark>? dirtyMarks,
    required Map<ScaleBinding, String> oldKeyMap,
    required Map<ScaleBinding, String> newKeyMap,
  }) {
    if (dirtyMarks == null) {
      return <String>{...oldKeyMap.values, ...newKeyMap.values};
    }

    final keys = <String>{};

    for (final entry in oldKeyMap.entries) {
      if (dirtyMarks.contains(entry.key.mark) || newKeyMap[entry.key] != entry.value) {
        keys.add(entry.value);
      }
    }

    for (final entry in newKeyMap.entries) {
      if (dirtyMarks.contains(entry.key.mark) || oldKeyMap[entry.key] != entry.value) {
        keys.add(entry.value);
      }
    }

    return keys;
  }

  /// 汇总候选比例尺组在更新前后关联的全部图形
  UniqueList<Mark> _collectAffectedMarks(
    Set<String> candidateKeys,
    Map<String, Set<Mark>> oldKeyMarkMap,
    Map<String, Set<Mark>> newKeyMarkMap,
  ) {
    final UniqueList<Mark> marks = UniqueList();
    for (final key in candidateKeys) {
      marks.addAll(oldKeyMarkMap[key] ?? const <Mark>{});
      marks.addAll(newKeyMarkMap[key] ?? const <Mark>{});
    }
    return marks;
  }

  /// 将候选比例尺状态写入缓存并广播实际变化
  /// 通知范围同时覆盖更新前后的绑定和图形
  Set<String> _applyScaleDiff({
    required Set<String> candidateKeys,
    required Map<String, Scale?> partialNextScaleMap,
    required Map<String, Set<ScaleBinding>> oldKeyBindingsMap,
    required Map<String, Set<ScaleBinding>> newKeyBindingsMap,
  }) {
    final changedKeys = <String>{};
    for (final key in candidateKeys) {
      final oldScale = _scaleMap[key];
      final newScale = partialNextScaleMap[key];
      if (_scaleEquals(oldScale, newScale)) continue;

      if (newScale == null) {
        _scaleMap.remove(key);
      } else {
        _scaleMap[key] = newScale;
      }

      final bindings = identical(oldKeyBindingsMap, newKeyBindingsMap)
          ? newKeyBindingsMap[key] ?? const <ScaleBinding>{}
          : <ScaleBinding>{...?oldKeyBindingsMap[key], ...?newKeyBindingsMap[key]};

      for (final binding in bindings) {
        _notify(binding, key, oldScale, newScale);
      }

      changedKeys.add(key);
    }
    return changedKeys;
  }

  bool _scaleEquals(Scale? a, Scale? b) {
    if (a == b) return true;
    // 单个 Mark 的极值改变后，共享轴或 nice 后的范围可能完全没变。
    // 只比较内置线性尺度，断轴、自定义子类及其他尺度保留各自的相等语义。
    return a is LinearScale &&
        b is LinearScale &&
        a.runtimeType == LinearScale &&
        b.runtimeType == LinearScale &&
        a.breaks == null &&
        b.breaks == null &&
        a.interpolate == ScaleUtils.createInterpolateValue &&
        b.interpolate == ScaleUtils.createInterpolateValue &&
        a.nice == b.nice &&
        a.clamp == b.clamp &&
        a.round == b.round &&
        a.unknown == b.unknown &&
        a.tickCount == b.tickCount &&
        a.tickMethod == b.tickMethod &&
        a.niceTickMethod == b.niceTickMethod &&
        listEquals(a.domain, b.domain) &&
        listEquals(a.range, b.range);
  }

  /// 将绑定到比例尺键的映射反转为按键分组的绑定集合
  Map<String, Set<ScaleBinding>> _invertKeyMap(Map<ScaleBinding, String> source) {
    final result = <String, Set<ScaleBinding>>{};
    for (final entry in source.entries) {
      result.putIfAbsent(entry.value, () => <ScaleBinding>{}).add(entry.key);
    }

    return result;
  }

  /// 按显式标识、通道独立、编码器独立、坐标共享的优先级生成比例尺键
  String _createScaleKey({
    required Context context,
    required Channel? channel,
    required Encoder encoder,
    required int encoderIndex,
    required Mark mark,
  }) {
    final scaleDim = _normalizeDim(encoder.dim);
    final explicitId = encoder.scaleId;
    if (explicitId != null && explicitId.isNotEmpty) {
      return 'S:${scaleDim.name}:$explicitId';
    }

    if (channel?.shouldUseIndependentScaleKey(mark) == true) {
      return 'direct:${mark.id}:${scaleDim.name}:$encoderIndex';
    }
    if (encoder.isIndependent) {
      return 'ind:${mark.id}:${scaleDim.name}:${scaleDim.isPosDim ? -1 : encoderIndex}';
    }

    return 'D:${context.coordKeyOfMark(mark)}:${scaleDim.name}';
  }

  /// 将同轴的位置维度归一化为统一的比例尺维度
  Dim _normalizeDim(Dim dim) {
    if (dim.isXPos) return Dim.x;
    if (dim.isYPos) return Dim.y;
    return dim;
  }

  /// 广播指定绑定的比例尺变化事件
  void _notify(ScaleBinding binding, String scaleKey, Scale? oldScale, Scale? newScale) {
    notify(ScaleChangeEvent(binding: binding, scaleKey: scaleKey, oldScale: oldScale, newScale: newScale));
  }
}

/// 标识 Mark 与 Encoder 的运行时绑定
/// 两者均按实例身份比较
final class ScaleBinding {
  final Mark mark;
  final Encoder encoder;

  const ScaleBinding({required this.mark, required this.encoder});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScaleBinding && identical(mark, other.mark) && identical(encoder, other.encoder);

  @override
  int get hashCode => Object.hash(identityHashCode(mark), identityHashCode(encoder));

  /// 当前绑定是否属于横轴位置维度
  bool get isXPos => encoder.dim.isXPos;
}

/// 保存同一比例尺组内的绑定及其通道
final class _ScaleRef {
  final ScaleBinding binding;
  final Channel channel;

  _ScaleRef({required this.binding, required this.channel});

  Mark get mark => binding.mark;
}

/// 描述指定运行时绑定的比例尺变化
final class ScaleChangeEvent {
  /// 发生变化的运行时绑定
  final ScaleBinding binding;

  /// 绑定对应的比例尺键
  final String scaleKey;

  /// 变化前的比例尺
  final Scale? oldScale;

  /// 变化后的比例尺
  final Scale? newScale;

  ScaleChangeEvent({required this.binding, required this.scaleKey, required this.oldScale, required this.newScale});

  /// 发生变化的图形
  Mark get mark => binding.mark;

  /// 发生变化的编码器
  Encoder get encoder => binding.encoder;
}

/// 描述一次比例尺同步构建的影响范围
final class ScaleBuildResult {
  /// 脏图形以及因共享比例尺受到波及的图形
  final UniqueList<Mark> affectedMarks;

  /// 比例尺实际发生变化的图形
  final UniqueList<Mark> changedScaleMarks;

  final Set<String> changedKeys;

  const ScaleBuildResult({required this.affectedMarks, required this.changedScaleMarks, this.changedKeys = const {}});

  /// 判断指定图形的比例尺是否在本次构建中发生变化
  bool scaleChangedFor(Mark mark) => changedScaleMarks.contains(mark);
}

/// 为视图节点提供比例尺变化事件的订阅和释放能力
mixin ScaleEventMixin on ViewNode {
  ListenerSubscription? _subscription;

  @override
  void onCreated() {
    super.onCreated();
    _subscription = context.scaleManager.listen(onScaleChanged, scaleListenerPriority);
  }

  /// 处理比例尺变化事件
  void onScaleChanged(ScaleChangeEvent e) {}

  /// 比例尺变化监听器的调用优先级
  Priority get scaleListenerPriority => Priority.normal;

  @override
  void dispose() {
    _subscription?.dispose();
    _subscription = null;
    super.dispose();
  }
}
