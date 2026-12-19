import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

typedef CompositionFieldAccessor = Object? Function(Object? data, int index);

abstract class Composition {
  final String id;
  final EdgeInsets padding;

  Composition({String? id, this.padding = EdgeInsets.zero}) : id = id == null || id.isEmpty ? IdUtil.randomId() : id;

  static Composition spaceLayer({required List<LayerItem> children, String? id, EdgeInsets padding = EdgeInsets.zero}) {
    return SpaceLayer(children: children, id: id, padding: padding);
  }

  static Composition spaceFlex({
    required List<FlexItem> children,
    Direction direction = Direction.h,
    double gap = 0,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return SpaceFlex(children: children, direction: direction, gap: gap, id: id, padding: padding);
  }

  static Composition facetRect({
    CompositionField? fieldX,
    CompositionField? fieldY,
    required List<String> coord,
    double gap = 8,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return FacetRect(fieldX: fieldX, fieldY: fieldY, coord: coord, gap: gap, id: id, padding: padding);
  }

  static Composition facetCircle({
    required CompositionField field,
    Num radius = const Num.percent(0.5),
    Angle startAngle = Angle.zero,
    Angle sweepAngle = Angle.full,
    required List<String> coord,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return FacetCircle(
      field: field,
      coord: coord,
      radius: radius,
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      id: id,
      padding: padding,
    );
  }

  static Composition repeatMatrix({
    required List<CompositionField> xFields,
    required List<CompositionField> yFields,
    required List<Mark> marks,
    List<Coord>? coord,
    double gap = 8,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return RepeatMatrix(
      xFields: xFields,
      yFields: yFields,
      marks: marks,
      coord: coord,
      gap: gap,
      id: id,
      padding: padding,
    );
  }

  ///根据不同的样式，构建组合树
  /// 使用 [coordViewMap] 按 ID 查找坐标系视图
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap);
}

abstract class SpaceComposition extends Composition {
  SpaceComposition({super.id, super.padding});
}

abstract class FaceComposition extends Composition {
  final List<String> coord;

  FaceComposition({super.id, super.padding, required this.coord});
}

final class CoordComposition extends Composition {
  final String coord;

  CoordComposition(this.coord);

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    final view = coordViewMap[coord];
    if (view == null) {
      throw StateError("Not found Coord");
    }
    return view;
  }
}

final class CompositionField {
  final String name;
  final CompositionFieldAccessor? accessor;

  const CompositionField(this.name, {this.accessor});

  Object? get(Object? data, int index) {
    final accessor = this.accessor;
    if (accessor != null) {
      return accessor(data, index);
    }
    if (data is Map) {
      return data[name];
    }
    if (data is BasicData) {
      return data[name];
    }
    if (data is List) {
      final listIndex = int.tryParse(name);
      if (listIndex != null) {
        return listIndex >= 0 && listIndex < data.length ? data[listIndex] : null;
      }
    }
    throw StateError('CompositionField($name) requires accessor for non-Map data.');
  }
}
