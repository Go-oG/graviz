import 'package:graviz/graviz.dart';

class ElementHighlightByColor extends ElementByInteraction {
  ElementHighlightByColor({
    super.enable,
    super.multiSelect = false,
    super.debounceWait,
    super.debounceLeading,
    super.debounceTrailing,
  }) : super(events: [TriggerEvent.hover], autoChangeState: false);

  @override
  void onHoverStart(Context c, GestureEvent event) => handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => handle(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    clearAll();
  }

  @override
  Object? getKey(MarkElement element) {
    return element.style.pickColor ?? element.style;
  }

  @override
  NodeState get hitState => NodeState.active;

  @override
  NodeState? get notHitState => NodeState.inactive;
}
