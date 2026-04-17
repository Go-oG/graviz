import 'package:graviz/graviz.dart';

sealed class LegendEvent extends ChartEvent {
  final List<LegendItem> legends;

  LegendEvent({required this.legends, super.bubbles, super.cancelable})
    : super(source: EventSource.internal);
}

class LegendHoverEvent extends LegendEvent {
  final LegendItem item;
  final bool enter;

  LegendHoverEvent({
    required super.legends,
    required this.item,
    required this.enter,
  });
}

class LegendItemClickEvent extends LegendEvent {
  final LegendItem item;

  LegendItemClickEvent({required this.item, required super.legends});
}

class LegendPageChangedEvent extends LegendEvent {
  final int pageIndex;

  LegendPageChangedEvent({required this.pageIndex, required super.legends});
}

class LegendSelectChangedEvent extends LegendEvent {
  final LegendItem item;

  LegendSelectChangedEvent({required this.item, required super.legends});

  bool get select => !item.disabled;
}

class LegendSelectedEvent extends LegendEvent {
  final LegendItem item;

  LegendSelectedEvent({required this.item, required super.legends});
}

class LegendUnSelectedEvent extends LegendEvent {
  final LegendItem item;

  LegendUnSelectedEvent({required this.item, required super.legends});
}

class LegendAction implements ChartAction {
  final List<LegendItem> result;
  final int? pageIndex;
  final LegendSnapshot? snapshot;

  const LegendAction({required this.result, this.pageIndex, this.snapshot});
}
