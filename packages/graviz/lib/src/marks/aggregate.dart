import 'dart:async';
import 'dart:ui';

import 'package:equatable/equatable.dart';
import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';

///一个通用的聚合布局Geom
///它负责将原始输入按照一定布局规则进行聚合，并产生新的数据集
///通常用于多对一的场景，例如 Delaunay 原始输入是一些点集，输出是点集构成的Shape 集
/// 它的原理是通过更改[DataProvider],在数据处理阶段就将最后的结果计算好
/// 它适用于原始数据本身就是坐标位置，不用进行二次转换为Shape
class AggregateMark<D> extends Mark<AggregateSets<D>> {
  final Fun2<List<D>, String> idFun;
  final AggregateLayout<D> layout;

  AggregateMark({
    required DataProvider<D> datas,
    required this.layout,
    required this.idFun,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.id,
    super.label,
    super.tooltip,
    List<Encoder<AggregateSets<D>>> encoders = const [],
    super.expectedStyleType = StyleType.fill,
    super.lineStyle,
    super.shapeBuilder,
    super.stateResolver,
  }) : super(
         dataProvider: _AggregateDataProvider(source: datas, layout: layout, idFun: idFun, idGetter: (node) => node.id),
         layoutTransform: _AggregateLayout(layout),
         encoders: encoders.where((encoder) => !encoder.dim.isPosDim).toList(),
         expectedCoordType: CoordType.custom,
         tileCache: false,
       );

  @override
  Mark<AggregateSets<D>> copyForComposition({
    required String id,
    required String coordId,
    bool Function(Object? data, int index)? filter,
    List<int> Function(List<Object?> source)? indexSelector,
    Map<Dim, CompositionField> fields = const {},
  }) {
    return copyWith(
      id: id,
      coordId: coordId,
      encoders: copyEncoders(fields),
      dataProvider: copyDataProvider(filter, indexSelector: indexSelector),
    );
  }

  @override
  Mark<AggregateSets<D>> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<AggregateSets<D>>> encoders,
    required DataProvider<Object?> dataProvider,
  }) {
    final sourceDataProvider = _sourceDataProviderForComposition(dataProvider);
    return AggregateMark<D>(
      id: id,
      coordId: coordId,
      datas: sourceDataProvider,
      layout: layout,
      idFun: idFun,
      transforms: rawInputTransforms,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      tooltip: tooltip,
      encoders: encoders.cast<Encoder<AggregateSets<D>>>(),
      expectedStyleType: expectedStyleType,
      lineStyle: lineStyle,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkType get markType => MarkType.aggregate;

  @override
  CoordType get expectedCoordType => CoordType.custom;

  @override
  MarkView asView(Context context) => AggregateView<D, AggregateMark<D>>(context, this);

  DataProvider<D> _sourceDataProviderForComposition(DataProvider<Object?> dataProvider) {
    if (dataProvider is DataProvider<D>) {
      return dataProvider;
    }
    throw StateError('AggregateMark composition requires a source DataProvider<$D>.');
  }
}

final class AggregateDataRuntime<D>
    extends LayoutRuntime<List<AggregateSets<D>>, AggregateSets<D>, Object, AggregateLayoutAttr, NoneLayoutAttr> {
  final Map<AggregateSets<D>, LeafElement> nodeMap;
  final Map<AggregateSets<D>, AggregateLayoutAttr> _attrMap;

  AggregateDataRuntime({
    required super.mark,
    required super.data,
    required super.context,
    required this.nodeMap,
    required Map<AggregateSets<D>, AggregateLayoutAttr> attrMap,
  }) : _attrMap = attrMap;

  @override
  AggregateLayoutAttr operator [](AggregateSets<D> v) {
    final attr = _attrMap.putIfAbsent(v, AggregateLayoutAttr.new);
    nodeMap[v]?.attr = attr;
    return attr;
  }

  @override
  void operator []=(AggregateSets<D> key, AggregateLayoutAttr v) {
    _attrMap[key] = v;
    nodeMap[key]?.attr = v;
  }

  @override
  NoneLayoutAttr edgeAttr(Object e) => NoneLayoutAttr();

  @override
  Iterable<MarkElement> get edgeElementList => const [];

  @override
  LeafElement? element(AggregateSets<D> value) => nodeMap[value];

  @override
  Iterable<LeafElement> get vertexElementList => nodeMap.values;
}

abstract class AggregateLayout<D> {
  const AggregateLayout();

  FutureOr<List<AggregateSets<D>>> layout(List<D> datas);

  FutureOr<Shape> buildShape(CoreMarkView view, AggregateSets<D> datas);
}

final class AggregateSets<D> {
  final String id;
  final List<AggregateValue<D>> values;

  AggregateSets({required this.id, required List<AggregateValue<D>> values}) : values = List.unmodifiable(values);

  AggregateSets<D> copyWith({String? id, List<AggregateValue<D>>? values}) {
    return AggregateSets(id: id ?? this.id, values: values ?? this.values);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AggregateSets && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

final class AggregateLayoutAttr extends LayoutAttr {
  Shape? shape;

  AggregateLayoutAttr({this.shape});

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, dash) {
    return shape ?? EmptyShape();
  }
}

final class AggregateValue<D> extends Equatable {
  final int index;
  final D value;
  final Offset offset;

  const AggregateValue({required this.index, required this.value, this.offset = Offset.zero});

  @override
  List<Object?> get props => [index, offset, value];

  AggregateValue<D> copyWith({int? index, D? value, Offset? offset}) {
    return AggregateValue(index: index ?? this.index, value: value ?? this.value, offset: offset ?? this.offset);
  }
}

final class _AggregateDataProvider<D> extends TransformDataProvider<D, AggregateSets<D>> {
  final AggregateLayout<D> layout;

  _AggregateDataProvider({
    required super.source,
    required this.layout,
    required Fun2<List<D>, String> idFun,
    super.idGetter,
  }) : super(
         converter: (v) async {
           final sets = await layout.layout(v);
           return [
             for (final set in sets) set.copyWith(id: idFun([for (final value in set.values) value.value])),
           ];
         },
       );
}

final class _AggregateLayout<D>
    extends MarkLayout<List<AggregateSets<D>>, AggregateSets<D>, Object, AggregateDataRuntime<D>> {
  final AggregateLayout<D> layout;

  _AggregateLayout(this.layout);

  @override
  void doLayout(CoreMarkView view, AggregateDataRuntime<D> dr, refresher) {
    final layoutRunId = _nextLayoutRunId();
    unawaited(Future.sync(() => _doLayout(view, dr, refresher, layoutRunId)));
  }

  int _layoutRunId = 0;

  @override
  void stopLayout() {
    _nextLayoutRunId();
    super.stopLayout();
  }

  int _nextLayoutRunId() => ++_layoutRunId;

  bool _isCurrentLayout(CoreMarkView view, AggregateDataRuntime<D> dr, int layoutRunId) {
    return layoutRunId == _layoutRunId && !view.isDisposed && identical(view.renderData, dr);
  }

  FutureOr<void> _doLayout(CoreMarkView view, AggregateDataRuntime<D> dr, refresher, int layoutRunId) async {
    try {
      for (var item in dr.data) {
        if (!_isCurrentLayout(view, dr, layoutRunId)) {
          return;
        }
        dr[item].shape = await layout.buildShape(view, item);
      }
      if (!_isCurrentLayout(view, dr, layoutRunId)) {
        return;
      }
      await refresher.rebuildShapes();
      if (!_isCurrentLayout(view, dr, layoutRunId)) {
        return;
      }
      refresher.layoutEnd();
    } catch (e, s) {
      logE('Aggregate layout failed: $e', s);
    }
  }

  @override
  AggregateDataRuntime<D> invert(
    context,
    Mark mark,
    List<AggregateSets<D>> data,
    List<LeafElement> nodeList,
    AggregateDataRuntime<D>? oldDR,
  ) {
    final vertexMap = <AggregateSets<D>, LeafElement>{};
    final attrMap = <AggregateSets<D>, AggregateLayoutAttr>{};
    for (var ele in nodeList) {
      final vertex = ele.datum.origin;
      if (vertex is AggregateSets<D>) {
        final attr = oldDR?._attrMap[vertex] ?? AggregateLayoutAttr();
        attrMap[vertex] = attr;
        ele.attr = attr;
        vertexMap[vertex] = ele;
      }
    }
    return AggregateDataRuntime(mark: mark, data: data, context: context, nodeMap: vertexMap, attrMap: attrMap);
  }

  @override
  bool get isDynamicLayout => false;
}

typedef AggregateView<D, G extends AggregateMark<D>> =
    CoreMarkView<List<AggregateSets<D>>, AggregateSets<D>, AggregateDataRuntime<D>, G>;
