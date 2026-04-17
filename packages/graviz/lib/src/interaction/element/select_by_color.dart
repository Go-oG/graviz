import 'package:graviz/graviz.dart';

class ElementSelectByColor extends ElementByInteraction {
  ElementSelectByColor({super.multiSelect, super.enable})
    : super(events: [TriggerEvent.tap], autoChangeState: true, debounceWait: Duration.zero);

  @override
  void onTap(Context c, GestureEvent event) => handle(c, event.position);

  @override
  Object? getKey(MarkElement element) => element.style.pickColor ?? element.style;

  @override
  NodeState get hitState => NodeState.selected;

  @override
  NodeState? get notHitState => NodeState.unselected;
}
