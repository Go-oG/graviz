import 'package:graviz/graviz.dart';

class ElementHighlightByX extends ElementByInteraction {
  ElementHighlightByX({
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
    if (element is LeafElement) {
      return element.datum.rowDimData(Dim.x);
    }
    if (element is ElementGroup && element.elementList.isNotEmpty) {
      final firstX = element.elementList.first.datum.rowDimData(Dim.x);
      if (firstX == null) {
        return null;
      }
      for (var i = 1; i < element.elementList.length; i++) {
        if (element.elementList[i].datum.rowDimData(Dim.x) != firstX) {
          return null;
        }
      }
      return firstX;
    }
    return null;
  }

  @override
  NodeState get hitState => NodeState.active;

  @override
  NodeState? get notHitState => NodeState.inactive;
}
