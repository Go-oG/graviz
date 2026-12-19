import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 单次命中的叶图元记录，保留所属视图、父组合图元及绘制顺序
class TooltipHit {
  final MarkView view;
  final LeafElement leaf;
  final ElementGroup? parentGroup;
  final int drawOrder;

  TooltipHit(this.view, this.leaf, {this.parentGroup, int? drawOrder}) : drawOrder = drawOrder ?? leaf.drawOrder;
}

/// 共享提示框模式下的坐标系空间索引
///
/// 缓存各图层有效叶图元在焦点轴上的投影与分组映射，支持二分查找最近分组及签名复用
class TooltipSelectionIndex {
  final CoordView coord;
  final int _coordLayoutVersion;
  final Offset _coordGlobalOffset;
  final Rect _coordWindowBox;
  final Offset _coordContentScale;
  final Offset _coordContentTranslation;
  final List<ViewIndexSignature> _viewSignatures;
  final List<TooltipIndexEntry> entries;
  final List<TooltipIndexEntry> _sortedEntries;
  final bool _isSortedByFocus;
  final bool _isCircular;

  /// 按共享分组键聚合且已按 drawOrder 预排序的图元列表，悬停热路径直接复用零拷贝
  final Map<Object, List<TooltipHit>> groups;

  TooltipSelectionIndex({
    required this.coord,
    required List<MarkView> views,
    required this.entries,
    required bool sortByFocus,
    required bool isCircular,
  }) : _coordLayoutVersion = coord.layoutVersion,
       _coordGlobalOffset = coord.globalOffset,
       _coordWindowBox = coord.windowBox,
       _coordContentScale = coord.contentScale,
       _coordContentTranslation = coord.contentTranslation,
       _viewSignatures = List<ViewIndexSignature>.generate(
         views.length,
         (i) => ViewIndexSignature.of(views[i]),
         growable: false,
       ),
       _sortedEntries = sortByFocus ? (List.of(entries)..sort(_compareEntries)) : const [],
       _isSortedByFocus = sortByFocus,
       _isCircular = isCircular,
       groups = _groupEntries(entries);

  /// 直接遍历 [targetViews] 校验缓存签名，命中缓存时无需分配视图列表。
  bool matches(CoordView targetCoord, Iterable<MarkView> targetViews) {
    if (!identical(coord, targetCoord) ||
        _coordLayoutVersion != targetCoord.layoutVersion ||
        _coordGlobalOffset != targetCoord.globalOffset ||
        _coordWindowBox != targetCoord.windowBox ||
        _coordContentScale != targetCoord.contentScale ||
        _coordContentTranslation != targetCoord.contentTranslation) {
      return false;
    }
    var index = 0;
    for (final view in targetViews) {
      if (index >= _viewSignatures.length || !_viewSignatures[index].matches(view)) {
        return false;
      }
      index++;
    }
    return index == _viewSignatures.length;
  }

  /// 按焦点轴定位分组。需要另一条辅助线时，在同一投影位置的组内选择离指针最近的点。
  TooltipIndexEntry? nearest(double focus, {Offset? pointer}) {
    final first = _nearestByFocus(focus);
    if (first == null || pointer == null || groups[first.groupKey]!.length == 1) return first;

    final candidates = _isSortedByFocus ? _sortedEntries : entries;
    final start = _isSortedByFocus ? _lowerBound(first.focus) : 0;
    var result = first;
    var distance = (first.centerGlobal - pointer).distanceSquared;
    for (var i = start; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (candidate.focus != first.focus) {
        if (_isSortedByFocus) break;
        continue;
      }
      if (candidate.groupKey != first.groupKey) continue;
      final next = (candidate.centerGlobal - pointer).distanceSquared;
      if (next < distance) {
        distance = next;
        result = candidate;
      }
    }
    return result;
  }

  TooltipIndexEntry? _nearestByFocus(double focus) {
    if (!focus.isFinite || entries.isEmpty) {
      return null;
    }
    if (!_isSortedByFocus) {
      return _nearestLinear(focus);
    }
    final upperIndex = _lowerBound(focus);
    TooltipIndexEntry? result;
    if (upperIndex < _sortedEntries.length) {
      result = _sortedEntries[upperIndex];
    }
    if (upperIndex > 0) {
      final lowerFocus = _sortedEntries[upperIndex - 1].focus;
      final lower = _sortedEntries[_lowerBound(lowerFocus)];
      if (result == null || _isNearer(lower, result, focus)) {
        result = lower;
      }
    }
    // 极坐标/螺旋坐标在 ±π 接缝处首尾相邻，需同时检查首尾两端候选
    if (_isCircular && _sortedEntries.length > 1) {
      final first = _sortedEntries.first;
      if (result == null || _isNearer(first, result, focus)) {
        result = first;
      }
      final lastFocus = _sortedEntries.last.focus;
      final last = _sortedEntries[_lowerBound(lastFocus)];
      if (_isNearer(last, result, focus)) {
        result = last;
      }
    }
    return result;
  }

  TooltipIndexEntry? _nearestLinear(double focus) {
    TooltipIndexEntry? result;
    var distance = double.infinity;
    for (final entry in entries) {
      final nextDistance = _focusDistance(entry.focus, focus);
      if (nextDistance < distance) {
        result = entry;
        distance = nextDistance;
      }
    }
    return result;
  }

  int _lowerBound(double focus) {
    var low = 0;
    var high = _sortedEntries.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (_sortedEntries[mid].focus < focus) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double _focusDistance(double a, double b) => TooltipUtil.axisDistance(a, b, isCircular: _isCircular);

  bool _isNearer(TooltipIndexEntry candidate, TooltipIndexEntry current, double focus) {
    final candidateDistance = _focusDistance(candidate.focus, focus);
    final currentDistance = _focusDistance(current.focus, focus);
    return candidateDistance < currentDistance ||
        (candidateDistance == currentDistance && candidate.order < current.order);
  }

  static int _compareEntries(TooltipIndexEntry a, TooltipIndexEntry b) {
    final focusOrder = a.focus.compareTo(b.focus);
    return focusOrder == 0 ? a.order.compareTo(b.order) : focusOrder;
  }

  static Map<Object, List<TooltipHit>> _groupEntries(List<TooltipIndexEntry> entries) {
    final result = <Object, List<TooltipHit>>{};
    for (final entry in entries) {
      result.putIfAbsent(entry.groupKey, () => <TooltipHit>[]).add(entry.hit);
    }
    for (final hits in result.values) {
      if (hits.length > 1) {
        hits.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
      }
    }
    return result;
  }
}

/// 空间索引中的单个叶图元候选条目，记录焦点轴位置与共享分组键
class TooltipIndexEntry {
  /// 索引项对应的叶图元及其所属视图
  final TooltipHit hit;

  /// 图元包围盒或顶点中心的全局坐标，用作最近图元的焦点
  final Offset centerGlobal;

  /// 图元中心沿 X 轴的局部坐标，极坐标和螺旋坐标下为绕窗口中心的角度（弧度）
  final double focus;

  /// 共享提示框的分组键
  final Object groupKey;

  /// 构建索引时的遍历顺序，距离相同时优先选择靠前的图元
  final int order;

  const TooltipIndexEntry({
    required this.hit,
    required this.centerGlobal,
    required this.focus,
    required this.groupKey,
    required this.order,
  });
}

/// 单个 [MarkView] 在构建索引时的状态快照，用于快速校验索引缓存是否仍有效
class ViewIndexSignature {
  final MarkView view;
  final int layoutVersion;
  final int storeRevision;
  final Offset globalOffset;
  final double scrollX;
  final double scrollY;

  ViewIndexSignature.of(this.view)
    : layoutVersion = view.layoutVersion,
      storeRevision = view.elementStore.revision,
      globalOffset = view.globalOffset,
      scrollX = view.scrollX,
      scrollY = view.scrollY;

  bool matches(MarkView other) =>
      identical(view, other) &&
      layoutVersion == other.layoutVersion &&
      storeRevision == other.elementStore.revision &&
      globalOffset == other.globalOffset &&
      scrollX == other.scrollX &&
      scrollY == other.scrollY;
}

/// 提示框一次命中查询的结果集合，包含命中图元、焦点位置及可选的共享分组上下文
class TooltipSelection {
  /// 本次选中的叶图元及其所属视图，尚未过滤提示项
  final List<TooltipHit> hits;

  /// 指示线和提示事件使用的全局焦点位置，未指定时指示线跟随指针
  final Offset? focusGlobal;

  /// 共享模式下命中的空间索引与分组键，用于同组移动时复用菜单内容
  final TooltipSelectionIndex? index;

  final Object? groupKey;

  const TooltipSelection({
    required this.hits,
    this.focusGlobal,
    this.index,
    this.groupKey,
  });
}
