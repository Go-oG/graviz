import 'package:graviz/graviz.dart';

class ElementSelectByX extends ElementSelectBase {
  ElementSelectByX({super.multiSelect, super.enable, super.toggleOnHit = true});

  @override
  Object? getKey(MarkElement element) => InteractionUtil.xKeyOfElement(element);
}
