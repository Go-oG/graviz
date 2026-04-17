import 'dart:async';

import 'package:graviz/graviz.dart';

final chartFactory = ChartFactory._();

final class ChartFactory {
  ChartFactory._();

  ///=================View Build=================
  late final List<MarkViewBuilder> _markViewBuilders = [];

  void registerViewBuilder(MarkViewBuilder builder) {
    _markViewBuilders.insert(0, builder);
  }

  void unregisterViewBuilder(MarkViewBuilder builder) {
    _markViewBuilders.remove(builder);
  }

  void clearViewBuilder() => _markViewBuilders.clear();

  MarkView createMarkView(Context context, Mark mark) {
    for (var sc in _markViewBuilders) {
      MarkView? v = sc.build(context, mark);
      if (v != null) {
        return v;
      }
    }
    return mark.asView(context);
  }

  ///=================Coord Build=================

  late final List<CoordViewBuilder> _coordBuilders = [];

  void registerCoordBuilder(CoordViewBuilder builder) {
    _coordBuilders.insert(0, builder);
  }

  void unregisterCoordBuilder(CoordViewBuilder builder) {
    _coordBuilders.remove(builder);
  }

  void clearCoordBuilder() => _coordBuilders.clear();

  CoordView createCoordView(Context context, Coord c) {
    for (var sc in _coordBuilders) {
      CoordView? v = sc.build(context, c);
      if (v != null) {
        return v;
      }
    }
    return c.asCoordView(context);
  }

  FutureOr<Shape?> createShape(MarkView view, ShapeSpec type, ShapeDesc desc) {
    final markBuilder = view.mark.shapeBuilder;
    final optionBuilders = view.context.option.shapeBuilders;
    // 默认路径不经过任何 builder，直接同步构建，避免为每个元素制造 Future
    if (markBuilder == null && optionBuilders.isEmpty) {
      return type.build(view, desc);
    }
    return _createShapeWithBuilders(view, type, desc, markBuilder, optionBuilders, 0);
  }

  ///按顺序尝试 mark/option 中的 builder，同步结果直接继续，只有异步 builder 才产生 Future
  static FutureOr<Shape?> _createShapeWithBuilders(
    MarkView view,
    ShapeSpec type,
    ShapeDesc desc,
    ShapeBuilder? markBuilder,
    List<ShapeBuilder> optionBuilders,
    int builderIndex,
  ) {
    final ShapeBuilder builder;
    if (builderIndex == 0) {
      final mark = markBuilder;
      if (mark == null) {
        return _createShapeWithBuilders(view, type, desc, markBuilder, optionBuilders, 1);
      }
      builder = mark;
    } else {
      final index = builderIndex - 1;
      if (index >= optionBuilders.length) {
        return type.build(view, desc);
      }
      builder = optionBuilders[index];
    }

    final result = builder(view, type, desc);
    final nextIndex = builderIndex + 1;
    if (result is Future<Shape?>) {
      return result.then(
        (shape) => shape ?? _createShapeWithBuilders(view, type, desc, markBuilder, optionBuilders, nextIndex),
      );
    }
    final shape = result;
    return shape ?? _createShapeWithBuilders(view, type, desc, markBuilder, optionBuilders, nextIndex);
  }

  final channelFactory = ChannelFactory();
}

interface class MarkViewBuilder {
  MarkView? build(Context context, Mark mark) {
    return null;
  }
}

interface class CoordViewBuilder {
  CoordView? build(Context context, Coord config) {
    return null;
  }
}
