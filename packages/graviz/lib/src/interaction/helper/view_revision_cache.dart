import 'package:graviz/graviz.dart';

/// 按 [MarkView] 与 [MarkView.elementStore] 的 `revision` 缓存派生索引，自动清理已销毁视图
class ViewRevisionCache<T> {
  final Map<MarkView, ({int revision, T data})> _entries = Map.identity();

  void pruneDisposed() {
    _entries.removeWhere((view, _) => view.isDisposed);
  }

  T? getIfValid(MarkView view) {
    final entry = _entries[view];
    if (entry != null && entry.revision == view.elementStore.revision) {
      return entry.data;
    }
    return null;
  }

  T getOrBuild(MarkView view, T Function(MarkView view) build) {
    final revision = view.elementStore.revision;
    final entry = _entries[view];
    if (entry != null && entry.revision == revision) {
      return entry.data;
    }
    final built = build(view);
    _entries[view] = (revision: revision, data: built);
    return built;
  }

  void put(MarkView view, T data) {
    _entries[view] = (revision: view.elementStore.revision, data: data);
  }

  void remove(MarkView view) => _entries.remove(view);

  void retainWhere(bool Function(MarkView view) test) {
    _entries.removeWhere((view, _) => !test(view));
  }

  Iterable<MarkView> get views => _entries.keys;

  void clear() => _entries.clear();
}
