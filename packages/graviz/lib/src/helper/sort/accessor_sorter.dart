import 'package:graviz/graviz.dart';

/// 按访问器函数返回值排序
final class AccessorSorter<T> implements Sorter<T> {
  final Object? Function(T value) accessor;

  const AccessorSorter(this.accessor);

  @override
  void sort(List<T> list) {
    if (list.length <= 1) return;
    list.sort((a, b) => CompareUtil.compareObj(accessor(a), accessor(b)));
  }
}
