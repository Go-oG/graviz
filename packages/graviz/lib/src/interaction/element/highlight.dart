import 'package:graviz/graviz.dart';

class ElementHighlight extends ElementHighlightBase {
  ElementHighlight({
    super.enable,
    super.multiSelect = false,
    super.debounceWait,
    super.debounceLeading,
    super.debounceTrailing,
  });

  @override
  bool get isSingleElementKey => true;

  @override
  Object? getKey(MarkElement element) => element;
}
