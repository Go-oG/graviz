import 'dart:math' as math;

import 'package:graviz/graviz.dart';

class RepeatMatrix extends Composition {
  final List<CompositionField> xFields;
  final List<CompositionField> yFields;
  final List<Mark> marks;
  final List<Coord> coord;
  final double gap;

  RepeatMatrix({
    required List<CompositionField> xFields,
    required List<CompositionField> yFields,
    required List<Mark> marks,
    List<Coord>? coord,
    this.gap = 8,
    super.id,
    super.padding,
  }) : xFields = List.unmodifiable(xFields),
       yFields = List.unmodifiable(yFields),
       marks = List.unmodifiable(marks),
       coord = List.unmodifiable(coord ?? const <Coord>[]);

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    final columnCount = math.max(1, xFields.length);
    final rows = <FlexItem>[];
    var cells = <FlexItem>[];
    for (final item in coord) {
      if (!coordViewMap.containsKey(item.id)) {
        continue;
      }
      cells.add(FlexItem(composition: CoordComposition(item.id)));
      if (cells.length == columnCount) {
        rows.add(
          FlexItem(
            composition: SpaceFlex(children: cells, direction: Direction.h, gap: gap),
          ),
        );
        cells = <FlexItem>[];
      }
    }
    if (cells.isNotEmpty) {
      rows.add(
        FlexItem(
          composition: SpaceFlex(children: cells, direction: Direction.h, gap: gap),
        ),
      );
    }
    return SpaceFlex(
      children: rows,
      direction: Direction.v,
      gap: gap,
      id: id,
      padding: padding,
    ).buildCompositionTree(context, coordViewMap);
  }
}
