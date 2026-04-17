import 'package:graviz/graviz.dart';

final class CompositionInfo implements Disposable {
  final ChartOption option;
  final List<Mark> marks;
  final List<Coord> coords;
  final Composition composition;
  final Map<Mark, Coord> markCoordMap;
  final Map<Coord, Composition> coordCompositionMap;
  final List<DataProvider> _ownedProviders;

  CompositionInfo._({
    required this.option,
    required List<Mark> marks,
    required List<Coord> coords,
    required this.composition,
    required Map<Mark, Coord> markCoordMap,
    required Map<Coord, Composition> coordCompositionMap,
    required List<DataProvider> ownedProviders,
  }) : marks = List.unmodifiable(marks),
       coords = List.unmodifiable(coords),
       markCoordMap = Map.unmodifiable(markCoordMap),
       coordCompositionMap = Map.unmodifiable(coordCompositionMap),
       _ownedProviders = ownedProviders;

  factory CompositionInfo.from(ChartOption option) {
    final compiled = _compileTree(option, option.composition, _CompositionIds(option));
    if (!compiled.didCompile) {
      return _build(option: option, marks: option.marks, coords: option.coord, composition: option.composition);
    }
    final replacedCoordIds = compiled.consumedSourceCoordIds.difference(compiled.referencedSourceCoordIds);
    final remainingCoords = <Coord>[
      for (final coord in option.coord)
        if (!replacedCoordIds.contains(coord.id)) coord,
      ...compiled.runtimeCoords,
    ];
    final remainingMarks = <Mark>[
      for (final mark in option.marks)
        if (!replacedCoordIds.contains(option.coordKeyOfMark(mark))) mark,
      ...compiled.runtimeMarks,
    ];
    return _build(
      option: option,
      marks: remainingMarks,
      coords: remainingCoords,
      composition: compiled.composition,
      extraSourceMarks: compiled.extraSourceMarks,
      compiled: true,
    );
  }

  static CompositionInfo _build({
    required ChartOption option,
    required List<Mark> marks,
    required List<Coord> coords,
    required Composition composition,
    List<Mark> extraSourceMarks = const [],
    bool compiled = false,
  }) {
    final coordById = <String, Coord>{for (final coord in coords) coord.id: coord};
    final markCoordMap = <Mark, Coord>{};

    for (final mark in marks) {
      final coordId = option.coordKeyOfMark(mark);
      final coord = coordById[coordId];
      if (coord == null) {
        throw StateError('Coord($coordId) not found for mark(${mark.id}).');
      }
      markCoordMap[mark] = coord;
    }

    final ownedProviders = <DataProvider>[];
    if (compiled) {
      final sourceProviders = Set<DataProvider>.identity();
      for (final mark in option.marks) {
        sourceProviders.add(mark.dataProvider);
      }
      for (final mark in extraSourceMarks) {
        sourceProviders.add(mark.dataProvider);
      }
      final seenOwned = Set<DataProvider>.identity();
      for (final mark in marks) {
        final provider = mark.dataProvider;
        if (provider is TransformDataProvider && !sourceProviders.contains(provider) && seenOwned.add(provider)) {
          ownedProviders.add(provider);
        }
      }
    }

    return CompositionInfo._(
      option: option,
      marks: marks,
      coords: coords,
      composition: composition,
      markCoordMap: markCoordMap,
      coordCompositionMap: {for (final coord in coords) coord: CoordComposition(coord.id)},
      ownedProviders: ownedProviders,
    );
  }

  @override
  void dispose() {
    for (final provider in _ownedProviders) {
      provider.dispose();
    }
  }
}

final class _CompiledNode {
  final Composition composition;
  final List<Coord> runtimeCoords;
  final List<Mark> runtimeMarks;
  final Set<String> consumedSourceCoordIds;
  final Set<String> referencedSourceCoordIds;
  final List<Mark> extraSourceMarks;
  final bool didCompile;

  const _CompiledNode({
    required this.composition,
    this.runtimeCoords = const [],
    this.runtimeMarks = const [],
    this.consumedSourceCoordIds = const {},
    this.referencedSourceCoordIds = const {},
    this.extraSourceMarks = const [],
    this.didCompile = false,
  });
}

final class _CompositionIds {
  final Set<String> _coords;
  final Set<String> _marks;
  final String _path;

  _CompositionIds(ChartOption option)
    : _coords = {for (final coord in option.coord) coord.id},
      _marks = {for (final mark in option.marks) mark.id},
      _path = '';

  _CompositionIds._(this._coords, this._marks, this._path);

  _CompositionIds child(int index) => _CompositionIds._(_coords, _marks, '$_path/$index');

  String coord(String id) => _reserve(_coords, _qualified(id));

  String mark(String id) => _reserve(_marks, _qualified(id));

  String _qualified(String id) => _path.isEmpty ? id : '$id:branch:$_path';

  static String _reserve(Set<String> used, String id) {
    var candidate = id;
    var suffix = 1;
    while (!used.add(candidate)) {
      candidate = '$id:${suffix++}';
    }
    return candidate;
  }
}

_CompiledNode _compileTree(ChartOption option, Composition composition, _CompositionIds ids) {
  if (composition is CoordComposition) {
    return _CompiledNode(composition: composition, referencedSourceCoordIds: {composition.coord});
  }
  if (composition is FacetRect) {
    return _FacetRectCompiler(option, composition, ids).compile();
  }
  if (composition is FacetCircle) {
    return _FacetCircleCompiler(option, composition, ids).compile();
  }
  if (composition is RepeatMatrix) {
    return _RepeatMatrixCompiler(option, composition, ids).compile();
  }
  if (composition is SpaceFlex) {
    var anyCompiled = false;
    final runtimeCoords = <Coord>[];
    final runtimeMarks = <Mark>[];
    final consumed = <String>{};
    final referenced = <String>{};
    final extraSourceMarks = <Mark>[];
    final nextChildren = <FlexItem>[];
    for (final (index, item) in composition.children.indexed) {
      final compiled = _compileTree(option, item.composition, ids.child(index));
      referenced.addAll(compiled.referencedSourceCoordIds);
      if (compiled.didCompile) {
        anyCompiled = true;
        runtimeCoords.addAll(compiled.runtimeCoords);
        runtimeMarks.addAll(compiled.runtimeMarks);
        consumed.addAll(compiled.consumedSourceCoordIds);
        extraSourceMarks.addAll(compiled.extraSourceMarks);
        nextChildren.add(FlexItem(composition: compiled.composition, ratio: item.ratio));
      } else {
        nextChildren.add(item);
      }
    }
    if (!anyCompiled) {
      return _CompiledNode(composition: composition, referencedSourceCoordIds: referenced);
    }
    return _CompiledNode(
      composition: SpaceFlex(
        children: nextChildren,
        direction: composition.direction,
        gap: composition.gap,
        id: composition.id,
        padding: composition.padding,
      ),
      runtimeCoords: runtimeCoords,
      runtimeMarks: runtimeMarks,
      consumedSourceCoordIds: consumed,
      referencedSourceCoordIds: referenced,
      extraSourceMarks: extraSourceMarks,
      didCompile: true,
    );
  }
  if (composition is SpaceLayer) {
    var anyCompiled = false;
    final runtimeCoords = <Coord>[];
    final runtimeMarks = <Mark>[];
    final consumed = <String>{};
    final referenced = <String>{};
    final extraSourceMarks = <Mark>[];
    final nextChildren = <LayerItem>[];
    for (final (index, item) in composition.children.indexed) {
      final compiled = _compileTree(option, item.child, ids.child(index));
      referenced.addAll(compiled.referencedSourceCoordIds);
      if (compiled.didCompile) {
        anyCompiled = true;
        runtimeCoords.addAll(compiled.runtimeCoords);
        runtimeMarks.addAll(compiled.runtimeMarks);
        consumed.addAll(compiled.consumedSourceCoordIds);
        extraSourceMarks.addAll(compiled.extraSourceMarks);
        nextChildren.add(
          LayerItem(
            child: compiled.composition,
            align: item.align,
            offset: item.offset,
            width: item.width,
            height: item.height,
            margin: item.margin,
          ),
        );
      } else {
        nextChildren.add(item);
      }
    }
    if (!anyCompiled) {
      return _CompiledNode(composition: composition, referencedSourceCoordIds: referenced);
    }
    return _CompiledNode(
      composition: SpaceLayer(children: nextChildren, id: composition.id, padding: composition.padding),
      runtimeCoords: runtimeCoords,
      runtimeMarks: runtimeMarks,
      consumedSourceCoordIds: consumed,
      referencedSourceCoordIds: referenced,
      extraSourceMarks: extraSourceMarks,
      didCompile: true,
    );
  }
  return _CompiledNode(composition: composition);
}

final class _FacetRectCompiler {
  final ChartOption option;
  final FacetRect facet;
  final _CompositionIds ids;

  _FacetRectCompiler(this.option, this.facet, this.ids);

  _CompiledNode compile() {
    if (facet.fieldX == null && facet.fieldY == null) {
      throw StateError('FacetRect requires fieldX or fieldY.');
    }
    if (facet.coord.isEmpty) {
      throw StateError('FacetRect requires at least one source coord.');
    }

    final sourceCoordMap = <String, Coord>{for (final coord in option.coord) coord.id: coord};
    final sourceCoordIds = <String>[];
    final sourceCoordIdSet = <String>{};
    for (final coordId in facet.coord) {
      if (!sourceCoordMap.containsKey(coordId)) {
        throw StateError('Coord($coordId) not found for FacetRect.');
      }
      if (sourceCoordIdSet.add(coordId)) {
        sourceCoordIds.add(coordId);
      }
    }

    final sourceMarks = option.marks.where((mark) => sourceCoordIdSet.contains(option.coordKeyOfMark(mark))).toList();
    final xValues = _fieldValues(facet.fieldX, sourceMarks);
    final yValues = _fieldValues(facet.fieldY, sourceMarks);
    final bucketCaches = <Mark, _FacetBuckets<(Object?, Object?)>>{
      for (final mark in sourceMarks)
        mark: _FacetBuckets(
          mark.copyDataProvider(null),
          (item, index) => (facet.fieldX?.get(item, index), facet.fieldY?.get(item, index)),
        ),
    };
    final runtimeCoords = <Coord>[];
    final runtimeMarks = <Mark>[];
    final rows = <FlexItem>[];

    for (var yIndex = 0; yIndex < yValues.length; yIndex++) {
      final yValue = yValues[yIndex];
      final cells = <FlexItem>[];
      for (var xIndex = 0; xIndex < xValues.length; xIndex++) {
        final xValue = xValues[xIndex];
        final coordIdMap = <String, String>{};
        final cellCoordCompositions = <LayerItem>[];

        for (final sourceCoordId in sourceCoordIds) {
          final sourceCoord = sourceCoordMap[sourceCoordId]!;
          final runtimeCoordId = ids.coord(_runtimeId(sourceCoordId, xValue, yValue, xIndex, yIndex));
          coordIdMap[sourceCoordId] = runtimeCoordId;
          runtimeCoords.add(sourceCoord.copyWith(id: runtimeCoordId));
          cellCoordCompositions.add(
            LayerItem(
              child: CoordComposition(runtimeCoordId),
              width: const SizeParams.match(),
              height: const SizeParams.match(),
            ),
          );
        }

        for (final mark in sourceMarks) {
          final sourceCoordId = option.coordKeyOfMark(mark);
          final runtimeCoordId = coordIdMap[sourceCoordId];
          if (runtimeCoordId == null) {
            continue;
          }
          final cache = bucketCaches[mark]!;
          runtimeMarks.add(
            mark.copyForComposition(
              id: ids.mark(_runtimeId(mark.id, xValue, yValue, xIndex, yIndex)),
              coordId: runtimeCoordId,
              indexSelector: (source) => cache.indicesFor(source, (xValue, yValue)),
            ),
          );
        }

        cells.add(FlexItem(composition: _layerComposition(cellCoordCompositions)));
      }

      rows.add(
        FlexItem(
          composition: SpaceFlex(children: cells, direction: Direction.h, gap: facet.gap),
        ),
      );
    }

    final runtimeComposition = SpaceFlex(
      children: rows,
      direction: Direction.v,
      gap: facet.gap,
      id: facet.id,
      padding: facet.padding,
    );

    return _CompiledNode(
      composition: runtimeComposition,
      runtimeCoords: runtimeCoords,
      runtimeMarks: runtimeMarks,
      consumedSourceCoordIds: sourceCoordIdSet,
      didCompile: true,
    );
  }

  List<Object?> _fieldValues(CompositionField? field, List<Mark> marks) {
    if (field == null) {
      return const [null];
    }
    return _compositionFieldValues(field, marks);
  }

  String _runtimeId(String sourceId, Object? xValue, Object? yValue, int xIndex, int yIndex) {
    return '$sourceId:facetRect:$xIndex:$yIndex:${_compositionValueId(xValue)}:${_compositionValueId(yValue)}';
  }
}

final class _FacetCircleCompiler {
  final ChartOption option;
  final FacetCircle facet;
  final _CompositionIds ids;

  _FacetCircleCompiler(this.option, this.facet, this.ids);

  _CompiledNode compile() {
    if (facet.coord.isEmpty) {
      throw StateError('FacetCircle requires at least one source coord.');
    }

    final sourceCoordMap = <String, Coord>{for (final coord in option.coord) coord.id: coord};
    final sourceCoordIds = <String>[];
    final sourceCoordIdSet = <String>{};
    for (final coordId in facet.coord) {
      if (!sourceCoordMap.containsKey(coordId)) {
        throw StateError('Coord($coordId) not found for FacetCircle.');
      }
      if (sourceCoordIdSet.add(coordId)) {
        sourceCoordIds.add(coordId);
      }
    }

    final sourceMarks = option.marks.where((mark) => sourceCoordIdSet.contains(option.coordKeyOfMark(mark))).toList();
    final values = _compositionFieldValues(facet.field, sourceMarks);
    final bucketCaches = <Mark, _FacetBuckets<Object?>>{
      for (final mark in sourceMarks) mark: _FacetBuckets(mark.copyDataProvider(null), facet.field.get),
    };
    final runtimeCoords = <Coord>[];
    final runtimeMarks = <Mark>[];
    final children = <Composition>[];

    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      final coordIdMap = <String, String>{};
      final layers = <LayerItem>[];
      for (final sourceCoordId in sourceCoordIds) {
        final runtimeCoordId = ids.coord('$sourceCoordId:facetCircle:$index:${_compositionValueId(value)}');
        coordIdMap[sourceCoordId] = runtimeCoordId;
        runtimeCoords.add(sourceCoordMap[sourceCoordId]!.copyWith(id: runtimeCoordId));
        layers.add(LayerItem(child: CoordComposition(runtimeCoordId)));
      }

      for (final mark in sourceMarks) {
        final runtimeCoordId = coordIdMap[option.coordKeyOfMark(mark)];
        if (runtimeCoordId == null) {
          continue;
        }
        final cache = bucketCaches[mark]!;
        runtimeMarks.add(
          mark.copyForComposition(
            id: ids.mark('${mark.id}:facetCircle:$index:${_compositionValueId(value)}'),
            coordId: runtimeCoordId,
            indexSelector: (source) => cache.indicesFor(source, value),
          ),
        );
      }
      children.add(_layerComposition(layers));
    }

    return _CompiledNode(
      composition: FacetCircle.runtime(
        field: facet.field,
        children: children,
        radius: facet.radius,
        startAngle: facet.startAngle,
        sweepAngle: facet.sweepAngle,
        id: facet.id,
        padding: facet.padding,
      ),
      runtimeCoords: runtimeCoords,
      runtimeMarks: runtimeMarks,
      consumedSourceCoordIds: sourceCoordIdSet,
      didCompile: true,
    );
  }
}

final class _RepeatMatrixCompiler {
  final ChartOption option;
  final RepeatMatrix repeat;
  final _CompositionIds ids;

  _RepeatMatrixCompiler(this.option, this.repeat, this.ids);

  _CompiledNode compile() {
    if (repeat.xFields.isEmpty || repeat.yFields.isEmpty) {
      throw StateError('RepeatMatrix requires at least one x field and one y field.');
    }
    if (repeat.marks.isEmpty) {
      throw StateError('RepeatMatrix requires at least one source mark.');
    }

    final rawCoords = repeat.coord.isEmpty ? option.coord : repeat.coord;
    if (rawCoords.isEmpty) {
      throw StateError('RepeatMatrix requires at least one source coord.');
    }
    final seenCoordIds = <String>{};
    final sourceCoords = <Coord>[
      for (final coord in rawCoords)
        if (seenCoordIds.add(coord.id)) coord,
    ];
    final runtimeCoords = <Coord>[];
    final runtimeMarks = <Mark>[];
    final rows = <FlexItem>[];

    for (var yIndex = 0; yIndex < repeat.yFields.length; yIndex++) {
      final yField = repeat.yFields[yIndex];
      final cells = <FlexItem>[];
      for (var xIndex = 0; xIndex < repeat.xFields.length; xIndex++) {
        final xField = repeat.xFields[xIndex];
        final coordIdMap = <String, String>{};
        final layers = <LayerItem>[];
        for (final sourceCoord in sourceCoords) {
          final runtimeCoordId = ids.coord('${sourceCoord.id}:repeatMatrix:$xIndex:$yIndex');
          coordIdMap[sourceCoord.id] = runtimeCoordId;
          runtimeCoords.add(sourceCoord.copyWith(id: runtimeCoordId));
          layers.add(LayerItem(child: CoordComposition(runtimeCoordId)));
        }

        for (final mark in repeat.marks) {
          final sourceCoordId = _coordIdOfMark(mark, sourceCoords);
          final runtimeCoordId = coordIdMap[sourceCoordId];
          if (runtimeCoordId == null) {
            continue;
          }
          runtimeMarks.add(
            mark.copyForComposition(
              id: ids.mark('${mark.id}:repeatMatrix:$xIndex:$yIndex'),
              coordId: runtimeCoordId,
              fields: {Dim.x: xField, Dim.y: yField},
            ),
          );
        }
        cells.add(FlexItem(composition: _layerComposition(layers)));
      }
      rows.add(
        FlexItem(
          composition: SpaceFlex(children: cells, direction: Direction.h, gap: repeat.gap),
        ),
      );
    }

    return _CompiledNode(
      composition: SpaceFlex(
        children: rows,
        direction: Direction.v,
        gap: repeat.gap,
        id: repeat.id,
        padding: repeat.padding,
      ),
      runtimeCoords: runtimeCoords,
      runtimeMarks: runtimeMarks,
      consumedSourceCoordIds: repeat.coord.isEmpty ? seenCoordIds : const {},
      extraSourceMarks: repeat.marks,
      didCompile: true,
    );
  }

  String _coordIdOfMark(Mark mark, List<Coord> coords) {
    final coordId = mark.coordId;
    if (coordId != null && coords.any((coord) => coord.id == coordId)) {
      return coordId;
    }
    for (final coord in coords) {
      if (coord.type == mark.expectedCoordType) {
        return coord.id;
      }
    }
    return coords.first.id;
  }
}

final class _FacetBuckets<K> {
  final DataProvider _provider;
  final K Function(Object? item, int index) _keyOf;
  int? _revision;
  Map<K, List<int>> _buckets = const {};

  _FacetBuckets(this._provider, this._keyOf);

  List<int> indicesFor(List<Object?> source, K key) {
    final revision = _provider.dataRevision;
    if (_revision != revision) {
      final map = <K, List<int>>{};
      for (var i = 0; i < source.length; i++) {
        (map[_keyOf(source[i], i)] ??= <int>[]).add(i);
      }
      _revision = revision;
      _buckets = map;
    }
    return _buckets[key] ?? const [];
  }
}

List<Object?> _compositionFieldValues(CompositionField field, List<Mark> marks) {
  final values = UniqueList<Object?>();
  for (final mark in marks) {
    final provider = mark.copyDataProvider(null);
    final dataList = provider.value.isNotEmpty
        ? provider.value
        : (provider is ConstDataProvider ? provider.dataList : provider.value);
    for (var index = 0; index < dataList.length; index++) {
      values.add(field.get(dataList[index], index));
    }
  }
  return List.unmodifiable(values);
}

Composition _layerComposition(List<LayerItem> items) {
  if (items.length == 1 && items.single.child is CoordComposition) {
    return items.single.child;
  }
  return SpaceLayer(children: items);
}

String _compositionValueId(Object? value) => Uri.encodeComponent(IdUtil.idOf(value, nullAsEmpty: false));
