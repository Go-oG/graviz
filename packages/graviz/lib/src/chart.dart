import 'package:collection/collection.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

typedef DrawStatsCallback = void Function(CanvasDrawSnapshot stats);

final class EngineConfig {
  /// 是否启用 Mark 分块渲染(Tile Cache)
  final bool enableMarkTiling;

  /// Mark Tile 最大缓存数量
  final int maxCacheMarkTiles;

  /// 是否显示 Tile 的调试边界
  final bool debugShowTileBounds;

  /// 绘制性能统计回调
  final DrawStatsCallback? onDrawStats;

  const EngineConfig({
    this.enableMarkTiling = true,
    this.maxCacheMarkTiles = 256,
    this.debugShowTileBounds = false,
    this.onDrawStats,
  });
}

///表格的通用配置
class ChartOption {
  final List<Mark> marks;
  final List<Coord> coord;
  final Composition composition;
  final List<Interaction> interactions;
  final ChartTitle? title;
  final Legend? legend;
  final AnimationSpec? animation;
  final Tooltip? toolTip;
  final GestureConfig gestureConfig;
  final EdgeInsets padding;
  final List<ShapeBuilder> shapeBuilders;
  final EngineConfig advanceConfig;

  ChartTheme _theme;

  factory ChartOption({
    required List<Mark> marks,
    List<Coord>? coord,
    Composition? composition,
    ChartTitle? title,
    Legend? legend,
    Tooltip? toolTip = const Tooltip(),
    AnimationSpec? animation,
    GestureConfig gestureConfig = const GestureConfig(),
    EdgeInsets padding = const EdgeInsets.all(0),
    EngineConfig advanceConfig = const EngineConfig(),
    ChartTheme theme = ChartTheme.light,
    List<Interaction>? interactions,
    List<ShapeBuilder> shapeBuilders = const [],
  }) {
    final coordList = _completeCoord(marks, coord);
    return ChartOption.build(
      marks: List.unmodifiable(marks),
      composition: composition ?? _defaultComposition(coordList),
      coord: List.unmodifiable(coordList),
      title: title,
      legend: legend,
      toolTip: toolTip,
      animation: animation,
      gestureConfig: gestureConfig,
      padding: padding,
      advanceConfig: advanceConfig,
      theme: theme,
      interactions: interactions,
      shapeBuilders: shapeBuilders,
    );
  }

  factory ChartOption.single({
    required Mark mark,
    List<Mark> overlays = const [],
    Coord? coord,
    ChartTitle? title,
    Legend? legend,
    Tooltip? toolTip = const Tooltip(),
    AnimationSpec? animation,
    GestureConfig gestureConfig = const GestureConfig(),
    EdgeInsets padding = const EdgeInsets.all(0),
    EngineConfig advanceConfig = const EngineConfig(),
    ChartTheme theme = ChartTheme.light,
    List<Interaction>? interactions,
    List<ShapeBuilder> shapeBuilders = const [],
  }) {
    return ChartOption(
      marks: [mark, ...overlays],
      coord: coord == null ? null : [coord],
      title: title,
      legend: legend,
      toolTip: toolTip,
      animation: animation,
      gestureConfig: gestureConfig,
      padding: padding,
      advanceConfig: advanceConfig,
      theme: theme,
      interactions: interactions,
      shapeBuilders: shapeBuilders,
    );
  }

  factory ChartOption.custom({
    required List<Mark> marks,
    ChartTitle? title,
    Legend? legend,
    Tooltip? toolTip = const Tooltip(),
    AnimationSpec? animation,
    GestureConfig gestureConfig = const GestureConfig(),
    EdgeInsets padding = const EdgeInsets.all(0),
    EngineConfig advanceConfig = const EngineConfig(),
    ChartTheme theme = ChartTheme.light,
    List<Interaction>? interactions,
    List<ShapeBuilder> shapeBuilders = const [],
  }) {
    return ChartOption(
      marks: List.unmodifiable(marks),
      coord: [CustomCoord()],
      title: title,
      legend: legend,
      toolTip: toolTip,
      animation: animation,
      gestureConfig: gestureConfig,
      padding: padding,
      advanceConfig: advanceConfig,
      theme: theme,
      interactions: interactions,
      shapeBuilders: shapeBuilders,
    );
  }

  ChartOption.build({
    required this.marks,
    required this.composition,
    required this.coord,
    this.title,
    this.legend,
    this.toolTip = const Tooltip(),
    this.animation,
    this.gestureConfig = const GestureConfig(),
    this.padding = const EdgeInsets.all(0),
    this.advanceConfig = const EngineConfig(),
    ChartTheme theme = ChartTheme.light,
    List<Interaction>? interactions,
    this.shapeBuilders = const [],
  }) : interactions = interactions ?? [TooltipInteraction()],
       _theme = theme;

  static List<Coord> _completeCoord(List<Mark> marks, List<Coord>? coord) {
    final result = <Coord>[];
    final coordIdSet = <String>{};
    for (final item in coord ?? const <Coord>[]) {
      if (coordIdSet.add(item.id)) {
        result.add(item);
      }
    }
    final hasUserCoord = result.isNotEmpty;
    for (final mark in marks) {
      String? coordId = mark.coordId?.trim();
      if (coordId == null || coordId.isEmpty) {
        coordId = null;
      }
      if (coordId != null) {
        if (!coordIdSet.contains(coordId)) {
          throw StateError("当前指定了coordId，当没对应的Coord配置");
        }
        mark.coordId = coordId;
        continue;
      }

      Coord? item;
      if (hasUserCoord && !mark.expectedCoordType.isCustom) {
        item = result.first;
      } else if (!mark.expectedCoordType.isCustom) {
        item = _findCoordByType(result, mark.expectedCoordType);
      }
      if (item == null) {
        item = _createDefaultCoord(mark.expectedCoordType);
        coordIdSet.add(item.id);
        result.add(item);
      }
      mark.coordId = item.id;
    }
    return result;
  }

  static Coord? _findCoordByType(List<Coord> coord, CoordType type) {
    if (type.isCustom) {
      return null;
    }
    for (final item in coord) {
      if (item.type == type) {
        return item;
      }
    }
    return null;
  }

  static Coord _createDefaultCoord(CoordType type, {String? id}) {
    return switch (type) {
      CoordType.grid => Cartesian(id: id),
      CoordType.polar => Polar(id: id),
      CoordType.theta => Theta(id: id),
      CoordType.helix => Helix(id: id),
      CoordType.radar => Radar(id: id),
      CoordType.parallel => Parallel(id: id),
      CoordType.custom => CustomCoord(id: id),
      CoordType.calendar => throw StateError('Calendar coord requires range and cannot be created automatically.'),
    };
  }

  static Composition _defaultComposition(List<Coord> coord) {
    return SpaceLayer(
      children: [
        for (final item in coord)
          LayerItem(
            child: CoordComposition(item.id),
            width: const SizeParams.match(),
            height: const SizeParams.match(),
          ),
      ],
    );
  }

  ChartTheme get theme => _theme;

  void updateTheme(ChartTheme value) {
    _theme = value;
  }

  void requestLayout(String markId) {
    final markView = context?.viewManager.markViewMap.values.firstWhereOrNull((e) => e.mark.id == markId);
    markView?.requestLayout(LayoutReason.forceLayout);
  }

  Context? get context => chartScope.getContext(this);

  EventDispatcher? get eventDispatcher => context?.eventDispatcher;

  EventSubscription? listenerEvent<T extends ChartEvent>(VoidFun1<T> call) {
    return context?.listenerEvent<T>(call);
  }

  String coordKeyOfMark(Mark mark) {
    final coordId = mark.coordId;
    if (coordId != null) {
      return coordId;
    }
    for (final item in coord) {
      if (item.type == mark.expectedCoordType) {
        return item.id;
      }
    }
    return 'auto:${mark.expectedCoordType.name}';
  }

  ///运行时结构是否等价
  ///
  ///等价时图表可以复用已有的 Context，仅更新配置引用；
  ///Mark/Coord/Composition 等持有运行时状态的对象必须保持同一实例。
  bool isRuntimeCompatible(ChartOption other) {
    if (identical(this, other)) {
      return true;
    }
    return _sameItems(marks, other.marks) &&
        _sameItems(coord, other.coord) &&
        identical(composition, other.composition) &&
        _sameItems(interactions, other.interactions) &&
        _sameItems(shapeBuilders, other.shapeBuilders) &&
        identical(animation, other.animation) &&
        identical(gestureConfig, other.gestureConfig) &&
        identical(title, other.title) &&
        identical(legend, other.legend) &&
        identical(toolTip, other.toolTip) &&
        identical(advanceConfig, other.advanceConfig) &&
        theme == other.theme;
  }

  static bool _sameItems<T>(List<T> a, List<T> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  ChartOption copyWith({
    List<Mark>? marks,
    List<Coord>? coord,
    Composition? composition,
    List<Interaction>? interactions,
    ChartTitle? title,
    Legend? legend,
    AnimationSpec? animation,
    Tooltip? toolTip,
    GestureConfig? gestureConfig,
    EdgeInsets? padding,
    List<ShapeBuilder>? shapeBuilders,
    EngineConfig? advanceConfig,
    ChartTheme? theme,
  }) {
    return ChartOption(
      marks: marks ?? this.marks,
      coord: coord ?? this.coord,
      composition: composition ?? this.composition,
      interactions: interactions ?? this.interactions,
      title: title ?? this.title,
      legend: legend ?? this.legend,
      animation: animation ?? this.animation,
      toolTip: toolTip ?? this.toolTip,
      gestureConfig: gestureConfig ?? this.gestureConfig,
      padding: padding ?? this.padding,
      shapeBuilders: shapeBuilders ?? this.shapeBuilders,
      advanceConfig: advanceConfig ?? this.advanceConfig,
      theme: theme ?? _theme,
    );
  }
}
