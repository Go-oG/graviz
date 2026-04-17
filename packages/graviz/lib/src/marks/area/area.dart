import 'package:graviz/graviz.dart';

enum AreaBaseline { zero, normalizedZero }

class AreaMark<D> extends PathMark<D> {
  final AreaBaseline baseline;

  AreaMark({
    required super.encoders,
    required super.dataProvider,
    this.baseline = AreaBaseline.zero,
    super.connectNull,
    super.transforms,
    super.hitBias,
    super.tooltip,
    super.animation = const AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.dash,
    super.shaderRectMode,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.expectedStyleType = StyleType.fill,
    super.stateResolver,
    super.closed,
  }) : super(layoutTransform: const AreaLayout());

  @override
  MarkView asView(Context context) => NormalMarkView<AreaMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return AreaMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      baseline: baseline,
      connectNull: connectNull,
      transforms: rawInputTransforms,
      hitBias: hitBias,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      dash: dash,
      shaderRectMode: shaderRectMode,
      label: label,
      lineStyle: lineStyle,
      shapeBuilder: shapeBuilder,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
      closed: closed,
    );
  }

  @override
  MarkType get markType => MarkType.area;

  @override
  StyleType get expectedStyleType => StyleType.both;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform(), const MaybeZeroPaddingTransform()];
  }
}

class AreaLayout extends PathLayout {
  const AreaLayout();

  @override
  List<MarkElement> createElements(Context context, Mark mark, List<LeafElement> source) {
    final groupData = SeriesHelper.group(source);
    final groupMap = groupData.first;
    final keys = groupData.second;
    final List<MarkElement> resultList = [];
    final stackList = <List<LeafElement>>[];
    final seriesList = <SeriesKey>[];
    for (final key in keys) {
      final nodes = groupMap[key];
      if (nodes == null || nodes.isEmpty) {
        continue;
      }
      stackList.add(nodes);
      seriesList.add(key);
    }

    stackList.each((e, i) {
      final element = AreaElement(
        context,
        upElementList: e,
        downElementList: i == 0 ? [] : stackList[i - 1],
        stackIndex: i,
        series: seriesList[i],
      );
      resultList.add(element);
    });
    return resultList;
  }
}
