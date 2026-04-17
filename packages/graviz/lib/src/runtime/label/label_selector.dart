import 'package:graviz/graviz.dart';

class LabelSelector {
  /// 是否依赖完整候选集合，自定义选择器默认按全量处理
  final bool requiresFullSet;

  const LabelSelector({this.requiresFullSet = true});

  Iterable<MarkElement> selectDrawLabel(Iterable<MarkElement> list) {
    return list;
  }
}

class FirstLabelSelector extends LabelSelector {
  @override
  Iterable<MarkElement> selectDrawLabel(Iterable<MarkElement> list) {
    final selected = <Object?, MarkElement>{};
    for (final element in list) {
      final candidate = _firstElementOf(element);
      if (candidate == null) {
        continue;
      }
      selected.putIfAbsent(_seriesOf(candidate), () => candidate);
    }
    return selected.values.toList();
  }
}

class LastLabelSelector extends LabelSelector {
  @override
  Iterable<MarkElement> selectDrawLabel(Iterable<MarkElement> list) {
    final selected = <Object?, MarkElement>{};
    for (final element in list) {
      final candidate = _lastElementOf(element);
      if (candidate == null) {
        continue;
      }
      selected[_seriesOf(candidate)] = candidate;
    }
    return selected.values.toList();
  }
}

MarkElement? _firstElementOf(MarkElement element) {
  if (element is ElementGroup) {
    final children = element.elementList;
    return children.isEmpty ? null : children.first;
  }
  return element;
}

MarkElement? _lastElementOf(MarkElement element) {
  if (element is ElementGroup) {
    final children = element.elementList;
    return children.isEmpty ? null : children.last;
  }
  return element;
}

Object? _seriesOf(MarkElement element) {
  if (element is ElementGroup) {
    return element.series;
  }
  if (element is LeafElement) {
    return element.datum.series ?? element.datum.pickSeriesValue();
  }
  return null;
}
