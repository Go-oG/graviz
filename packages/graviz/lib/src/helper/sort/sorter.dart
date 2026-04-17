import 'package:graviz/graviz.dart';

typedef DataRowComparator = int Function(DataRow a, DataRow b);

typedef MarkComparator = int Function(Datum a, Datum b);

/// 排序器抽象接口
abstract interface class Sorter<T> {
  const Sorter();

  void sort(List<T> list);
}

class FunctionSorter<T> implements Sorter<T> {
  final CompareFun<T> compare;

  const FunctionSorter(this.compare);

  @override
  void sort(List<T> list) {
    list.sort(compare);
  }
}

abstract class SorterUtil {
  SorterUtil._();

  static DataRowComparator fieldsOrder(List<Dim> dims) {
    return (a, b) {
      for (final dim in dims) {
        final c = CompareUtil.compareObj(a[dim], b[dim]);
        if (c != 0) return c;
      }
      return 0;
    };
  }

  static MarkComparator markFieldsOrder(List<Dim> dims) {
    return (a, b) {
      for (final dim in dims) {
        final c = CompareUtil.compareObj(a.rowDimData(dim), b.rowDimData(dim));
        if (c != 0) return c;
      }
      return 0;
    };
  }
}
