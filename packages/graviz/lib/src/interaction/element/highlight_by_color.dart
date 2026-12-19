import 'package:graviz/graviz.dart';

class ElementHighlightByColor extends ElementHighlightBase {
  ElementHighlightByColor({
    super.enable,
    super.multiSelect = false,
    super.debounceWait,
    super.debounceLeading,
    super.debounceTrailing,
  });

  @override
  Object? getKey(MarkElement element) => InteractionUtil.colorKeyOfElement(element);
}
