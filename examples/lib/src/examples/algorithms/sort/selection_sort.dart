import 'shared.dart';
import '../../source_code.g.dart';

final selectionSortExample = buildSortExample(
  sourceCode: exampleSources['algorithms/sort/selection_sort.dart']!,
  title: '选择排序',
  imagePath:
      'assets/previews/algorithms/sort/selection_sort.gif',
  buildSteps: _buildSelectionSortSteps,
);

List<SortStep> _buildSelectionSortSteps(List<int> values) {
  final steps = <SortStep>[SortStep(values)];
  final sorted = <int>{};

  for (var start = 0; start < values.length; start++) {
    var minimum = start;
    steps.add(SortStep(values, active: [minimum], sorted: sorted));

    for (var index = start + 1; index < values.length; index++) {
      steps.add(
        SortStep(values, active: [minimum], comparing: [index], sorted: sorted),
      );
      if (values[index] >= values[minimum]) {
        continue;
      }
      minimum = index;
      steps.add(SortStep(values, active: [minimum], sorted: sorted));
    }

    if (minimum != start) {
      final value = values[start];
      values[start] = values[minimum];
      values[minimum] = value;
      steps.add(SortStep(values, active: [start, minimum], sorted: sorted));
    }
    sorted.add(start);
    steps.add(SortStep(values, sorted: sorted));
  }

  return steps;
}
