import 'package:graviz/graviz.dart';

class DrillDownEvent extends ChartEvent {
  DrillDownEvent({required super.source});
}

class DrillUpEvent extends ChartEvent {
  DrillUpEvent({required super.source});
}

class NodeExpandedEvent extends ChartEvent {
  NodeExpandedEvent({required super.source});
}

class NodeCollapsedEvent extends ChartEvent {
  NodeCollapsedEvent({required super.source});
}

class DrillDownAction implements ChartAction {
  DrillDownAction();
}

class DrillUpAction implements ChartAction {
  DrillUpAction();
}

class ExpandNodeAction implements ChartAction {
  ExpandNodeAction();
}

class CollapseNodeAction implements ChartAction {
  CollapseNodeAction();
}
