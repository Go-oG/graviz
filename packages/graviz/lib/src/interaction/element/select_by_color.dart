import 'package:graviz/graviz.dart';

class ElementSelectByColor extends ElementSelectBase {
  ElementSelectByColor({super.multiSelect, super.enable, super.toggleOnHit = true});

  @override
  Object? getKey(MarkElement element) => InteractionUtil.colorKeyOfElement(element);
}
