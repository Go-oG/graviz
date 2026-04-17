import 'shared.dart';
import '../../source_code.g.dart';

final bubbleSortExample = buildSortExample(
  sourceCode: exampleSources['algorithms/sort/bubble_sort.dart']!,
  title: '冒泡排序',
  imagePath:
      'assets/previews/algorithms/sort/bubble_sort.gif',
  buildSteps: _buildBubbleSortSteps,
);

List<SortStep> _buildBubbleSortSteps(List<int> values) {
  final steps = <SortStep>[SortStep(values)];
  final sorted = <int>{};

  for (var end = values.length - 1; end > 0; end--) {
    for (var index = 0; index < end; index++) {
      steps.add(
        SortStep(values, comparing: [index, index + 1], sorted: sorted),
      );
      if (values[index] <= values[index + 1]) {
        continue;
      }
      final value = values[index];
      values[index] = values[index + 1];
      values[index + 1] = value;
      steps.add(SortStep(values, active: [index, index + 1], sorted: sorted));
    }
    sorted.add(end);
    steps.add(SortStep(values, sorted: sorted));
  }

  sorted.add(0);
  steps.add(SortStep(values, sorted: sorted));
  return steps;
}
