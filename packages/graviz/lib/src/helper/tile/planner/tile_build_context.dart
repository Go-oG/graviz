import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// Tile 构建上下文
final class TileBuildContext {
  final MarkView view;
  final int dataCount;
  final Rect contentRect;
  final Rect? viewportRect;

  final MarkType markType;
  final List<Rect> elementRects;
  final double elementScale;
  final List<Object>? _xScaleDomain;
  final List<Object>? _yScaleDomain;

  late final List<Object> xScaleDomain = _xScaleDomain ?? TilePlanUtil.scaleDomain(view.scaleOf(mark, Dim.x));
  late final List<Object> yScaleDomain = _yScaleDomain ?? TilePlanUtil.scaleDomain(view.scaleOf(mark, Dim.y));

  TileBuildContext({
    required this.view,
    required this.dataCount,
    required this.contentRect,
    required this.viewportRect,
    required this.markType,
    required this.elementRects,
    required this.elementScale,
    List<Object>? xScaleDomain,
    List<Object>? yScaleDomain,
  }) : _xScaleDomain = xScaleDomain,
       _yScaleDomain = yScaleDomain;

  factory TileBuildContext.of(MarkView view, int dataCount, Rect viewportRect, {Rect? projectedBounds}) {
    final elements = view.elementStore.values();
    final rects = TilePlanUtil.collectElementRects(elements);
    final scale = rects.isEmpty ? 1.0 : max(1.0, dataCount / rects.length);
    final coord = view.coord;
    final viewport = coord.viewport;
    final contentSize =
        projectedBounds?.size ?? (viewport is ProjectedCoordViewport ? viewport.contentViewSize : coord.contentSize);
    final origin = projectedBounds?.topLeft ?? Offset.zero;
    return TileBuildContext(
      view: view,
      dataCount: dataCount,
      contentRect: Offset.zero & contentSize,
      viewportRect: viewportRect.shift(-origin),
      markType: view.mark.markType,
      elementRects: origin == Offset.zero ? rects : [for (final rect in rects) rect.shift(-origin)],
      elementScale: scale,
    );
  }

  Mark get mark => view.mark;

  CoordView get coord => view.coord;

  CoordType get coordType => coord.coordType;

  Size get viewSize => Size(view.width, view.height);

  Size get contentSize {
    if (coord.viewport is ProjectedCoordViewport && TilePlanUtil.isUsableSize(contentRect.size)) {
      return contentRect.size;
    }
    final paintRect = coord.paintBoundary?.asRect;
    if (paintRect != null && TilePlanUtil.isUsableSize(paintRect.size)) {
      return paintRect.size;
    }
    final coordSize = coord.contentSize;
    if (TilePlanUtil.isUsableSize(coordSize)) return coordSize;
    if (viewportRect != null && TilePlanUtil.isUsableSize(viewportRect!.size)) {
      return viewportRect!.size;
    }
    if (TilePlanUtil.isUsableSize(viewSize)) return viewSize;
    return const Size(1, 1);
  }
}
