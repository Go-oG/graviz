import 'package:graviz/graviz.dart';

/// 按维度字段对 DataRow 排序
final class FieldDataRowSorter implements Sorter<DataRow> {
  final List<Dim> dims;

  const FieldDataRowSorter(this.dims);

  @override
  void sort(List<DataRow> list) {
    if (dims.isEmpty || list.length <= 1) return;
    list.sort(SorterUtil.fieldsOrder(dims));
  }
}

/// 按维度字段对 Mark 排序
final class FieldMarkSorter implements Sorter<Datum> {
  final List<Dim> dims;

  const FieldMarkSorter(this.dims);

  @override
  void sort(List<Datum> list) {
    if (dims.isEmpty || list.length <= 1) return;
    list.sort(SorterUtil.markFieldsOrder(dims));
  }
}
