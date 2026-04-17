import 'package:graviz/graviz.dart';

enum LifecycleType {
  beforeRender,
  afterRender,
  afterLayout,
  beforeLayout,
  mount,
  dispose,
}

class LifecycleEvent extends ProgramEvent {
  final Context context;
  final ChartOption option;
  final LifecycleType type;

  LifecycleEvent({required this.context, required this.option, required this.type});
}

enum LifecycleOp { repaint, relayout }

class LifecycleAction implements ChartAction {
  final LifecycleOp op;

  const LifecycleAction({required this.op});
}
