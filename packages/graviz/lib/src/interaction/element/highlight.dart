import 'package:graviz/graviz.dart';

class ElementHighlight extends ElementByInteraction {
  ElementHighlight({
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
  bool get isSingleElementKey => true;

  @override
  Object? getKey(MarkElement element) => element;

  @override
  NodeState get hitState => NodeState.active;

  @override
  NodeState? get notHitState => NodeState.inactive;
}
