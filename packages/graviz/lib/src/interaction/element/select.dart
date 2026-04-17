import 'package:graviz/graviz.dart';

class ElementSelect extends ElementByInteraction {
  /// 是否允许点击已选中的元素时取消选中
  final bool toggleOnHit;

  ElementSelect({super.multiSelect, super.enable, this.toggleOnHit = true})
    : super(events: [TriggerEvent.tap], autoChangeState: toggleOnHit, debounceWait: Duration.zero);

  @override
  bool get isSingleElementKey => true;

  @override
  void onTap(Context c, GestureEvent event) => handle(c, event.position);

  @override
  Object? getKey(MarkElement element) => element;

  @override
  NodeState get hitState => NodeState.selected;

  @override
  NodeState? get notHitState => NodeState.unselected;
}
