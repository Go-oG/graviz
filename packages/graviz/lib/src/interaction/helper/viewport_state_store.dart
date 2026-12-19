import 'package:graviz/graviz.dart';

/// 按 `(CoordView, AxisDim)` 托管视口原始快照并在恢复/停用时自动清理失效视图
class ViewportStateStore {
  final Map<CoordView, Map<AxisDim, ViewportAxisSnapshot>> _entries = Map.identity();

  bool get isEmpty => _entries.isEmpty;

  Iterable<CoordView> get views => _entries.keys;

  void pruneDisposed() {
    _entries.removeWhere((view, _) => view.isDisposed);
  }

  bool contains(CoordView view, AxisDim dim) => _entries[view]?.containsKey(dim) ?? false;

  ViewportAxisSnapshot? get(CoordView view, AxisDim dim) => _entries[view]?[dim];

  /// 仅在尚未记录该轴快照时保存原始状态
  ViewportAxisSnapshot recordOnce(CoordView view, AxisDim dim, Viewport viewport, {double? appliedMaxZoom}) {
    final axes = _entries.putIfAbsent(view, () => <AxisDim, ViewportAxisSnapshot>{});
    return axes.putIfAbsent(dim, () => ViewportAxisSnapshot.capture(viewport, appliedMaxZoom: appliedMaxZoom));
  }

  /// 更新已记录快照的 [appliedMaxZoom]（若未记录则先捕获原始状态）
  void recordAppliedMaxZoom(CoordView view, AxisDim dim, Viewport viewport, double appliedMaxZoom) {
    final axes = _entries.putIfAbsent(view, () => <AxisDim, ViewportAxisSnapshot>{});
    final existing = axes[dim];
    axes[dim] = existing == null
        ? ViewportAxisSnapshot.capture(viewport, appliedMaxZoom: appliedMaxZoom)
        : existing.copyWith(appliedMaxZoom: appliedMaxZoom);
  }

  /// 记录视图本身（例如不按单轴记录的 WindowZoom）
  Map<AxisDim, ViewportAxisSnapshot> touchView(CoordView view) =>
      _entries.putIfAbsent(view, () => <AxisDim, ViewportAxisSnapshot>{});

  Map<AxisDim, ViewportAxisSnapshot>? removeView(CoordView view) => _entries.remove(view);

  void removeWhere(bool Function(CoordView view, Map<AxisDim, ViewportAxisSnapshot> axes) test) {
    _entries.removeWhere(test);
  }

  void forEach(void Function(CoordView view, AxisDim dim, ViewportAxisSnapshot snapshot) visitor) {
    for (final entry in _entries.entries) {
      if (entry.key.isDisposed) continue;
      for (final axisEntry in entry.value.entries) {
        visitor(entry.key, axisEntry.key, axisEntry.value);
      }
    }
  }

  void clear() => _entries.clear();
}

