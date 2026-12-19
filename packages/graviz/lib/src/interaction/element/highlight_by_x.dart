import 'package:graviz/graviz.dart';

class ElementHighlightByX extends ElementHighlightBase {
  ElementHighlightByX({
    super.enable,
    super.multiSelect = false,
    super.debounceWait,
    super.debounceLeading,
    super.debounceTrailing,
  });

  @override
  Object? getKey(MarkElement element) => InteractionUtil.xKeyOfElement(element);
}
