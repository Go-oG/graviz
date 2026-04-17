import 'package:graviz/graviz.dart';

class RangeYMark<D> extends BaseRangeMark<D> {
  RangeYMark({
    required super.encoders,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.cornerRadius,
    super.dash,
    super.dataProvider,
    super.expectedStyleType = StyleType.fill,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape,
    super.expectedCoordType,
  }) : super(extendX: true, extendY: false);

  @override
  MarkView asView(Context context) => RangeView(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return RangeYMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      cornerRadius: cornerRadius,
      dash: dash,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      transforms: rawInputTransforms,
    );
  }

  @override
  MarkType get markType => const MarkType("rangeY", 2);
}
