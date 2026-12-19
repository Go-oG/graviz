import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

final class ShapeChannel extends VisualChannel<ShapeKey> implements RangeFillChannel {
  static final Map<String, ShapeSpec> _shapeTypeByName = {
    for (final type in ShapeSpec.kNormalList) type.name: type,
    "empty": const EmptyShapeSpec(),
  };

  ShapeChannel(super.encoder);

  @override
  List<ShapeKey> defaultRangeValues(Context context, DataType? dataType) {
    final themeTypes = context.option.theme.shapeTypes;
    UniqueList<ShapeSpec> typeList = UniqueList();
    typeList.addAll(themeTypes);
    return typeList.mapIndexed((i, v) => ShapeKey(i, v)).toList();
  }

  @override
  ShapeKey? parseToAttr(Mark mark, Object? v) {
    if (v is ShapeKey) {
      return v;
    }
    if (v is ShapeSpec) {
      return ShapeKey(0, v);
    }
    if (v is String) {
      final type = _parseShapeType(v);
      if (type != null) {
        return ShapeKey(0, type);
      }
    }
    return null;
  }

  ShapeSpec? _parseShapeType(String value) {
    return _shapeTypeByName[value];
  }
}
