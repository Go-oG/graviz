import 'package:graviz/graviz.dart';

class SetFilterEvent extends ChartEvent {
  final Object filterId;
  final Set<Mark> marks;

  SetFilterEvent({required this.filterId, required this.marks, required super.source});
}

class ToggleFilter extends ChartEvent {
  ToggleFilter({required super.source});
}

class ClearFilter extends ChartEvent {
  final Object filterId;

  ClearFilter({required this.filterId, required super.source});
}

class SetFilterAction implements ChartAction {
  final Object filterId;
  final Set<Mark> marks;
  final DatumTester filter;
  final EventSource source;

  SetFilterAction({
    required this.filterId,
    required Iterable<Mark> marks,
    required this.filter,
    this.source = EventSource.interaction,
  }) : marks = Set.unmodifiable(Set<Mark>.identity()..addAll(marks));
}

class ToggleFilterAction implements ChartAction {
  ToggleFilterAction();
}

class ClearFilterAction implements ChartAction {
  final Object filterId;
  final EventSource source;

  ClearFilterAction({required this.filterId, this.source = EventSource.interaction});
}
