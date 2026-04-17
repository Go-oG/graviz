import 'package:graviz/graviz.dart';

class PolygonMark<D> extends PointMark<D> {
  PolygonMark({
    required super.encoders,
    required super.dataProvider,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.transforms,
    super.id,
    super.tooltip,
    super.lineStyle,
    super.tileCache,
    super.label,
    super.shapeBuilder,
    super.expectedStyleType = StyleType.fill,
    super.stateResolver,
  }) : super(layoutTransform: const PolygonLayout());

  @override
  NormalMarkView asView(Context context) => NormalMarkView<PolygonMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return PolygonMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      transforms: rawInputTransforms,
      tooltip: tooltip,
      lineStyle: lineStyle,
      tileCache: tileCache,
      label: label,
      shapeBuilder: shapeBuilder,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkType get markType => MarkType.polygon;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform()];
  }
}
