import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class Mark<D> {
  String? coordId;

  late final String id;
  final List<Encoder<D>> encoders;

  @protected
  final List<MarkTransform> rawInputTransforms;
  final DataLabel? label;
  final AnimationSpec? animation;
  final Tooltip? tooltip;
  final bool clip;
  final bool tileCache;
  final Color? backgroundColor;
  final List<double> dash;
  final LineStyle lineStyle;
  final ShapeBuilder? shapeBuilder;
  final StateResolver stateResolver;
  final MarkLayout? layoutTransform;

  ///期望的坐标类型，该字段用于当用户没有显示指定坐标系时创建坐标系
  final CoordType expectedCoordType;

  final StyleType expectedStyleType;
  final ShapeSpec defaultShape;

  //=============内部变量======================
  final LateVar<DataProvider<D>> _dataProviderVar = LateVar();
  final LateVar<List<MarkTransform>> _transformVar = LateVar();

  Mark({
    required List<Encoder<D>> encoders,
    DataProvider<D>? dataProvider,
    List<MarkTransform>? transforms,
    String? id,
    this.coordId,
    this.animation,
    this.tooltip,
    this.label,
    this.backgroundColor,
    this.clip = true,
    this.tileCache = true,
    this.dash = const [],
    this.lineStyle = const NormalLineStyle(),
    this.shapeBuilder,
    this.layoutTransform,
    this.expectedStyleType = StyleType.fill,
    required this.expectedCoordType,
    this.defaultShape = ShapeSpec.rect,
    this.stateResolver = StateResolvers.defaultResolver,
  }) : encoders = List.from(encoders),
       rawInputTransforms = List.unmodifiable(transforms ?? const []) {
    this.id = (id == null || id.isEmpty) ? "$runtimeType:${IdUtil.randomId()}" : id;
    if (dataProvider != null) {
      _dataProviderVar.value = dataProvider;
    }
  }

  MarkView asView(Context context);

  MarkType get markType;

  List<MarkTransform> get transforms {
    if (_transformVar.hasValue) {
      return _transformVar.value;
    }
    List<MarkTransform> tmpList = [...preInferenceTransform()];
    if (rawInputTransforms.isNotEmpty) {
      tmpList.addAll(rawInputTransforms);
    }
    tmpList.addAll(postInferenceTransform());
    _transformVar.value = List.unmodifiable(tmpList);
    return _transformVar.value;
  }

  @internal
  List<MarkTransform> get inputTransforms => rawInputTransforms;

  DataProvider<D> get dataProvider {
    if (_dataProviderVar.hasValue) {
      return _dataProviderVar.value;
    }
    _dataProviderVar.value = onBuildDataProvider();
    return _dataProviderVar.value;
  }

  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  });

  @internal
  Mark copyForComposition({
    required String id,
    required String coordId,
    bool Function(Object? data, int index)? filter,
    List<int> Function(List<Object?> source)? indexSelector,
    Map<Dim, CompositionField> fields = const {},
  }) {
    final provider = copyDataProvider(filter, indexSelector: indexSelector);
    return copyWith(id: id, coordId: coordId, encoders: copyEncoders(fields), dataProvider: provider);
  }

  @protected
  List<Encoder<D>> copyEncoders(Map<Dim, CompositionField> fields) {
    return encoders.map((encoder) {
      final field = fields[encoder.dim];
      if (field == null) {
        return encoder.copy();
      }
      return Encoder<D>.of(
        dim: encoder.dim,
        accessor: field.get,
        fieldName: field.name,
        scaleId: encoder.scaleId,
        scale: encoder.scale,
        independent: encoder.independent,
      );
    }).toList();
  }

  @internal
  DataProvider<D> copyDataProvider(
    bool Function(Object? data, int index)? filter, {
    List<int> Function(List<Object?> source)? indexSelector,
  }) {
    final provider = dataProvider;
    if (indexSelector != null) {
      return TransformDataProvider<D, D>(
        source: provider,
        converter: (source) {
          final indices = indexSelector(source);
          return [for (final i in indices) source[i]];
        },
        idGetter: provider.idGetter,
      );
    }
    if (filter == null) {
      return provider;
    }
    return TransformDataProvider<D, D>(
      source: provider,
      converter: (source) {
        final result = <D>[];
        for (var i = 0; i < source.length; i++) {
          final item = source[i];
          if (filter(item, i)) {
            result.add(item);
          }
        }
        return result;
      },
      idGetter: provider.idGetter,
    );
  }

  @protected
  DataProvider<D> onBuildDataProvider() {
    throw UnsupportedError("");
  }

  List<MarkTransform> preInferenceTransform() => const [];

  List<MarkTransform> postInferenceTransform() => const [];

  Size defaultNodeSize(LeafElement node) => const Size.square(8);

  ///为布局生成的边元素解析样式
  PaintStyle? edgeStyleOf(Object? edge) => null;

  PaintStyle defaultNodeStyle(MarkElement node) {
    Color color = const Color(0xFF000000);
    StyleType type = StyleType.side;
    if (node is LeafElement) {
      color = node.context.option.theme.getSeriesColor(node.datum.pickSeriesValue().index);
      type = node.mark.expectedStyleType;
    } else if (node is ElementGroup) {
      color = node.context.option.theme.getSeriesColor(node.series.index);
      type = node.mark.expectedStyleType;
    }
    return PaintStyle.from(color, type);
  }

  AnimationSpec? animationConfig(Context c, LayoutReason reason, AnimationType type, {int objCount = -1}) {
    if (type == AnimationType.none) {
      return null;
    }
    AnimationSpec? res = animation ?? c.option.animation;
    if (res == null) {
      return null;
    }
    if (type == AnimationType.layout) {
      if (res.enter == null && res.update == null && res.exit == null) {
        return null;
      }
      return res;
    }
    final spec = res.update;
    if (spec == null) {
      return null;
    }
    if (objCount > 0 && spec.threshold > 0 && objCount > spec.threshold) {
      return null;
    }
    return res;
  }

  LabelPosition getLabelPosition(MarkElement node) {
    LabelPosition? v = label?.position?.call(node);
    v ??= defaultLabelPosition;
    return v ?? LabelPosition.top;
  }

  @protected
  LabelPosition? get defaultLabelPosition => null;
}
