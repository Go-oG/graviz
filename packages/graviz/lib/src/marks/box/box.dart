import 'package:graviz/graviz.dart';

enum BoxType {
  boxplot(5),
  candlestick(4);

  final int minCount;

  const BoxType(this.minCount);
}

class BoxMark<D> extends PointMark<D> {
  final BoxType boxType;

  /// 箱体及须端帽占用分类槽位的宽度比例。
  final double widthRatio;

  BoxMark({
    required super.encoders,
    this.boxType = BoxType.candlestick,
    this.widthRatio = 1,
    required super.dataProvider,
    super.transforms,
    super.animation = const AnimationSpec(enter: AnimData(animation: GrowInYAnimation())),
    super.backgroundColor,
    super.coordId,
    super.clip,
    super.id,
    super.tooltip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.expectedStyleType = StyleType.fill,
    super.shapeBuilder,
    super.stateResolver,
  }) : assert(widthRatio > 0 && widthRatio <= 1),
       super(layoutTransform: const BoxLayout());

  @override
  NormalMarkView asView(Context context) => NormalMarkView<BoxMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return BoxMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      boxType: boxType,
      widthRatio: widthRatio,
      transforms: rawInputTransforms,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      tooltip: tooltip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      expectedStyleType: expectedStyleType,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkType get markType => MarkType.box;

  @override
  StyleType get expectedStyleType => StyleType.side;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform()];
  }
}

///只能按照分组进行布局
class BoxLayout extends StaticMarkLayout {
  const BoxLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as BoxMark;
    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }
      final layout = BoxHelper.compute(datum: element.datum, boxType: mark.boxType);
      if (layout == null) {
        element.clearAttr();
        continue;
      }

      var region = element.attr;
      if (region is! BoxLayoutAttr) {
        region = BoxLayoutAttr(mark.boxType);
      }
      region.xList = _resizeCrossAxis(layout.xList, mark.widthRatio);
      region.yList = _resizeCrossAxis(layout.yList, mark.widthRatio);
      element.attr = region;
    }
  }

  List<Normalized> _resizeCrossAxis(List<Normalized> positions, double ratio) {
    if (ratio == 1 || positions.length != BoxHelper.secondaryPointCount) return positions;
    final center = (positions.first + positions.last) / 2;
    final halfWidth = (positions.last - positions.first) / 2;
    final scaled = Normalized(halfWidth.value * ratio);
    return [center - scaled, center + scaled];
  }
}
