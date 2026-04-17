import 'package:graviz/graviz.dart';

class PathMark<D> extends PointMark<D> {
  final double hitBias;
  final ShaderRectMode shaderRectMode;
  final bool connectNull;
  final bool? closed;

  PathMark({
    required super.encoders,
    required super.dataProvider,
    this.hitBias = 2,
    this.shaderRectMode = ShaderRectMode.plot,
    this.connectNull = false,
    this.closed,
    super.dash,
    super.transforms,
    super.animation = const AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
    super.backgroundColor,
    super.coordId,
    super.clip,
    super.id,
    super.tooltip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.expectedStyleType = StyleType.side,
    super.stateResolver,
    super.layoutTransform = const PathLayout(),
  });

  @override
  MarkView asView(Context context) => NormalMarkView<PathMark>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return PathMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      hitBias: hitBias,
      shaderRectMode: shaderRectMode,
      connectNull: connectNull,
      closed: closed,
      dash: dash,
      transforms: rawInputTransforms,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      tooltip: tooltip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkType get markType => MarkType.path;

  @override
  StyleType get expectedStyleType => StyleType.side;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform()];
  }

  ///是否应该封闭路径
  bool shouldClosePath(CoordView? coord) {
    if (closed != null) {
      return closed!;
    }
    if (coord is BasicPolarView && coord is! ThetaCoordView) {
      return coord.sweepAngle.radians.abs() >= Angle.full.radians - kAccuracy;
    }
    return false;
  }
}

class PathLayout extends PointLayout {
  const PathLayout();

  @override
  List<MarkElement> createElements(Context context, Mark mark, List<LeafElement> source) {
    final groupData = SeriesHelper.group(source);
    final groupMap = groupData.first;
    final keys = groupData.second;
    final List<PathElement> resultList = [];
    for (final key in keys) {
      final source = groupMap[key];
      if (source == null || source.isEmpty) {
        continue;
      }
      resultList.add(PathElement(context, elementList: source, series: key));
    }
    return resultList;
  }

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as PathMark;
    for (final group in elementList.whereType<ElementGroup>()) {
      group.elementList.sort((a, b) => compareElements(view, mark, a, b));
    }
    super.layout(view, elementList);
  }

  int compareElements(CoreMarkView view, PathMark mark, LeafElement a, LeafElement b) {
    return a.datum.index.compareTo(b.datum.index);
  }

  Normalized? pickPathPosition(CoreMarkView view, LeafElement node, {required bool isX}) {
    return PositionPicker.pick(node.datum, view.scaleOf(view.mark, isX ? Dim.x : Dim.y), isX: isX);
  }

  @override
  void sortElements(MarkView view, List<MarkElement> elements) {
    const PathDrawSorter().sort(view, elements);
  }
}
