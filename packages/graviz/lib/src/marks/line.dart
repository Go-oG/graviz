import 'package:graviz/graviz.dart';

///直线
class LineMark<D> extends PathMark<D> {
  final bool? compareByX;

  LineMark({
    required super.encoders,
    required super.dataProvider,
    super.connectNull,
    super.closed,
    this.compareByX,
    super.transforms,
    super.animation,
    super.backgroundColor,
    super.coordId,
    super.clip,
    super.id,
    super.tooltip,
    super.hitBias,
    super.dash,
    super.shaderRectMode,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.expectedStyleType = StyleType.side,
    super.stateResolver,
  }) : super(layoutTransform: const LineLayout());

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return LineMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      connectNull: connectNull,
      closed: closed,
      compareByX: compareByX,
      transforms: rawInputTransforms,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      tooltip: tooltip,
      hitBias: hitBias,
      dash: dash,
      shaderRectMode: shaderRectMode,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkType get markType => MarkType.line;

  @override
  StyleType get expectedStyleType => StyleType.side;

  @override
  LabelPosition? get defaultLabelPosition => LabelPosition.follow;
}

class LineLayout extends PathLayout {
  const LineLayout();

  @override
  int compareElements(CoreMarkView view, PathMark mark, LeafElement a, LeafElement b) {
    final lineMark = mark as LineMark;
    bool? compareByX = lineMark.compareByX;
    if (compareByX == null) {
      final xd = a.rawXData?.firstOrNull;
      final yd = a.rawYData?.firstOrNull;
      if (xd is! num) {
        compareByX = true;
      } else if (yd is num) {
        compareByX = true;
      } else {
        compareByX = false;
      }
    }

    final ad = pickPathPosition(view, a, isX: compareByX);
    final bd = pickPathPosition(view, b, isX: compareByX);
    if (ad != null && bd != null) {
      return ad.value.compareTo(bd.value);
    }
    return a.datum.index.compareTo(b.datum.index);
  }
}
