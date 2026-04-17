import 'package:graviz/graviz.dart';

class ElementSelectByX extends ElementByInteraction {
  ElementSelectByX({super.multiSelect, super.enable})
    : super(events: [TriggerEvent.tap], autoChangeState: true, debounceWait: Duration.zero);

  @override
  void onTap(Context c, GestureEvent event) => handle(c, event.position);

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
  NodeState get hitState => NodeState.selected;

  @override
  NodeState? get notHitState => NodeState.unselected;
}
