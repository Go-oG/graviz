import 'package:graviz/graviz.dart';

class PathDrawSorter extends DrawSorter {
  const PathDrawSorter({this.desc = false});
  final bool desc;

  @override
  void sort(MarkView<Mark<dynamic>> view, List<MarkElement> list) {
    final indexed = <_SortItem>[for (int i = 0; i < list.length; i++) _SortItem(list[i], i)];
    indexed.sort((a, b) {
      int c = _compareElement(a.element, b.element);
      if (c != 0) {
        return desc ? -c : c;
      }
      return a.originIndex.compareTo(b.originIndex);
    });
    for (int i = 0; i < list.length; i++) {
      list[i] = indexed[i].element;
    }
  }

  int _compareElement(MarkElement a, MarkElement b) {
    final al = _elementLayer(a);
    final bl = _elementLayer(b);
    int c = al.compareTo(bl);
    if (c != 0) return c;
    if (a is ElementGroup && b is ElementGroup) {
      c = _compareElementGroup(a, b);
      if (c != 0) return c;
      return 0;
    }
    if (a is LeafElement && b is LeafElement) {
      return _compareObject(a.datum.index, b.datum.index);
    }
    c = a.drawOrder.compareTo(b.drawOrder);
    if (c != 0) return c;
    return 0;
  }

  int _compareElementGroup(ElementGroup a, ElementGroup b) {
    // 1. series 顺序
    final as = a.series.index;
    final bs = b.series.index;
    int c = as.compareTo(bs);
    if (c != 0) return c;

    // 2. group 顺序
    final ag = _groupDrawOrder(a);
    final bg = _groupDrawOrder(b);
    c = ag.compareTo(bg);
    if (c != 0) return c;

    final aFirst = a.elementList.isNotEmpty ? a.elementList.first.datum : null;
    final bFirst = b.elementList.isNotEmpty ? b.elementList.first.datum : null;
    return _compareObject(aFirst?.group?.index, bFirst?.group?.index);
  }

  int _elementLayer(MarkElement e) {
    if (e is ElementGroup) return 1;
    if (e is LeafElement) return 2;
    return 0;
  }

  int _groupDrawOrder(ElementGroup group) {
    if (group.elementList.isEmpty) {
      return 0;
    }
    return group.elementList.minBy((a, b) => a.datum.index.compareTo(b.datum.index))!.datum.index;
  }

  int _compareObject(Object? a, Object? b) {
    if (identical(a, b)) return 0;
    if (a == null) return -1;
    if (b == null) return 1;

    if (a is Comparable && b is Comparable && a.runtimeType == b.runtimeType) {
      try {
        return a.compareTo(b);
      } catch (e, s) {
        logE('Comparable.compareTo failed, falling back to string comparison: $e', s);
      }
    }

    return a.toString().compareTo(b.toString());
  }
}

class _SortItem {
  const _SortItem(this.element, this.originIndex);

  final MarkElement element;
  final int originIndex;
}
