import '../../../model/base.dart';
import 'bubble_sort.dart' as e0;
import 'insertion_sort.dart' as e2;
import 'selection_sort.dart' as e1;

final sortGroup = ExampleGroup("排序", [
  e0.bubbleSortExample,
  e1.selectionSortExample,
  e2.insertionSortExample,
]);
