import 'shared.dart';
import '../../source_code.g.dart';

final insertionSortExample = buildSortExample(
  sourceCode: exampleSources['algorithms/sort/insertion_sort.dart']!,
  title: '插入排序',
  imagePath:
      'assets/previews/algorithms/sort/insertion_sort.gif',
  buildSteps: _buildInsertionSortSteps,
);

List<SortStep> _buildInsertionSortSteps(List<int> values) {
  final steps = <SortStep>[
    SortStep(values),
    SortStep(values, sorted: const [0]),
  ];

  for (var end = 1; end < values.length; end++) {
    var index = end;
    while (index > 0) {
      steps.add(SortStep(values, comparing: [index - 1, index]));
      if (values[index - 1] <= values[index]) {
        break;
      }
      final value = values[index];
      values[index] = values[index - 1];
      values[index - 1] = value;
      steps.add(SortStep(values, active: [index - 1, index]));
      index--;
    }
    steps.add(
      SortStep(
        values,
        sorted: [for (var index = 0; index <= end; index++) index],
      ),
    );
  }

  return steps;
}
