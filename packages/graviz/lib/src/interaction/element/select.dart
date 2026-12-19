import 'package:graviz/graviz.dart';

class ElementSelect extends ElementSelectBase {
  ElementSelect({
    super.multiSelect,
    super.enable,
    super.toggleOnHit = true,
    super.debounceLeading,
    super.debounceTrailing,
  });

  @override
  bool get isSingleElementKey => true;

  @override
  Object? getKey(MarkElement element) => element;
}
