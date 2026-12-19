import 'dart:collection';
import 'dart:math' as math;

import 'package:graviz/graviz.dart';

final class MarkElementStore implements Disposable {
  final Map<Mark, List<LeafElement>> _markNodeMap = {};
  final Map<Mark, List<Datum>> _syncedDatumListMap = {};
  late final UnmodifiableMapView<Mark, List<LeafElement>> _markNodeMapView = UnmodifiableMapView(_markNodeMap);

  UnmodifiableMapView<Mark, List<LeafElement>> get markNodeMap => _markNodeMapView;

  Iterable<LeafElement> markNodes(Mark mark) => _markNodeMap[mark] ?? const <LeafElement>[];

  Iterable<LeafElement> get orderNodeIterable => _markNodeMap.values.expand((nodes) => nodes);

  List<LeafElement> get orderNodeSnapshot => orderNodeIterable.toList();

  bool containsMark(Mark mark) => _markNodeMap.containsKey(mark);

  bool hasNodeStructure(Mark mark, int markLength) {
    final nodes = _markNodeMap[mark];
    return nodes != null && nodes.length == markLength;
  }

  /// 判断当前存储的节点是否与 [frame] 的 [Datum] 列表一一对应同步
  bool isSyncedWithFrame(Mark mark, DataFrame? frame) {
    if (frame == null) return false;
    final synced = _syncedDatumListMap[mark];
    return synced != null && identical(synced, frame.datumList) && hasNodeStructure(mark, frame.datumList.length);
  }

  void remove(Mark mark) {
    _syncedDatumListMap.remove(mark);
    _disposeNodes(_markNodeMap.remove(mark));
  }

  bool isRangePatchIdentitySafe(
    Mark mark,
    List<IntRange> ranges,
    Map<Mark, DataFrame> dataFrameMap, {
    bool rangesMerged = false,
  }) {
    if (ranges.isEmpty) {
      return false;
    }
    final markList = dataFrameMap[mark]?.datumList;
    final nodes = _markNodeMap[mark];
    if (markList == null || nodes == null || markList.length != nodes.length) {
      return false;
    }
    final merged = rangesMerged ? ranges : Range.mergeRanges(ranges);
    if (merged.isEmpty) {
      return false;
    }

    int rangeIndex = 0;
    IntRange? current = merged.first;
    for (int i = 0; i < markList.length; i++) {
      while (current != null && i >= current.end) {
        rangeIndex += 1;
        current = rangeIndex < merged.length ? merged[rangeIndex] : null;
      }
      final inRange = current != null && i >= current.start && i < current.end;
      if (inRange) {
        continue;
      }
      if (nodes[i].datum.id != markList[i].id) {
        return false;
      }
    }
    return true;
  }

  void fullBuild(Context context, Iterable<Mark> dirtyMarks, Map<Mark, DataFrame> dataFrameMap) {
    for (final mark in dirtyMarks) {
      final newDatumList = dataFrameMap[mark]?.datumList ?? const <Datum>[];
      final oldNodeList = _markNodeMap.remove(mark);

      if (newDatumList.isEmpty) {
        _syncedDatumListMap.remove(mark);
        continue;
      }

      // 等长更新优先保留同位置、同 ID 的节点，只为错位或被替换的节点建立索引。
      // 过滤改变了可见行的顺序时，仍能按 ID 找回移动的节点。
      final oldNodeMap = <String, List<LeafElement>>{};
      final aligned = oldNodeList?.length == newDatumList.length ? oldNodeList : null;
      if (oldNodeList != null) {
        for (var i = 0; i < oldNodeList.length; i++) {
          final node = oldNodeList[i];
          if (aligned != null && node.datum.id == newDatumList[i].id) continue;
          (oldNodeMap[node.datum.id] ??= <LeafElement>[]).add(node);
        }
      }

      final newNodeList = List<LeafElement>.generate(newDatumList.length, (index) {
        final datum = newDatumList[index];
        if (aligned != null && aligned[index].datum.id == datum.id) return _reuse(aligned[index], datum);
        final candidates = oldNodeMap[datum.id];
        if (candidates != null && candidates.isNotEmpty) return _reuse(candidates.removeLast(), datum);
        return LeafElement(context, datum: datum);
      }, growable: false);

      _markNodeMap[mark] = newNodeList;
      _syncedDatumListMap[mark] = newDatumList;
    }
  }

  LeafElement _reuse(LeafElement node, Datum datum) {
    node.invalidatePendingSync();
    node.datum = datum;
    node.drawOrder = datum.index;
    return node;
  }

  void patchRanges(Context context, Mark mark, List<IntRange> ranges, Map<Mark, DataFrame> dataFrameMap) {
    final newMarkList = dataFrameMap[mark]?.datumList;
    final nodes = _markNodeMap[mark];
    if (newMarkList == null || nodes == null || newMarkList.length != nodes.length) {
      fullBuild(context, [mark], dataFrameMap);
      return;
    }

    for (final range in ranges) {
      final start = math.max(0, range.start);
      final end = math.min(newMarkList.length, range.end);
      for (int i = start; i < end; i++) {
        final datum = newMarkList[i];
        final existing = nodes[i];
        if (existing.datum.id == datum.id) {
          _reuse(existing, datum);
        } else {
          nodes[i] = LeafElement(context, datum: datum);
        }
      }
    }
    _syncedDatumListMap[mark] = newMarkList;
  }

  void _disposeNodes(Iterable<LeafElement>? nodes) {
    if (nodes == null) return;
    for (final node in nodes) {
      node.dispose();
    }
  }

  @override
  void dispose() {
    for (final nodes in _markNodeMap.values) {
      _disposeNodes(nodes);
    }
    _markNodeMap.clear();
    _syncedDatumListMap.clear();
  }
}
