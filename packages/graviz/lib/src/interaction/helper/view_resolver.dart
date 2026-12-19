import 'package:graviz/graviz.dart';

/// 快路径反查元素所属 [MarkView]：优先通过 [MarkElement.mark] 查表，兜底时懒建全图索引
class ElementViewResolver {
  final Map<Mark, MarkView> _markViewMap;
  Map<Element, MarkView>? _fallbackViewOf;

  ElementViewResolver(this._markViewMap);

  MarkView? resolve(Element element) {
    if (element is MarkElement) {
      return _markViewMap[element.mark];
    }
    final fallback = _fallbackViewOf ??= InteractionUtil.elementViewMap(_markViewMap.values);
    return fallback[element];
  }
}
