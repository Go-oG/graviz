import 'package:graviz/graviz.dart';

/// 视口单轴原始状态快照
class ViewportAxisSnapshot {
  final double zoom;
  final double scroll;
  final double maxZoom;
  final NormalizedRange dataRange;
  final double appliedMaxZoom;

  ViewportAxisSnapshot.capture(Viewport viewport, {double? appliedMaxZoom})
    : zoom = viewport.zoom,
      scroll = viewport.scroll,
      maxZoom = viewport.maxZoom,
      dataRange = viewport.dataRange,
      appliedMaxZoom = appliedMaxZoom ?? viewport.maxZoom;

  ViewportAxisSnapshot copyWith({double? appliedMaxZoom}) => ViewportAxisSnapshot._(
    zoom: zoom,
    scroll: scroll,
    maxZoom: maxZoom,
    dataRange: dataRange,
    appliedMaxZoom: appliedMaxZoom ?? this.appliedMaxZoom,
  );

  const ViewportAxisSnapshot._({
    required this.zoom,
    required this.scroll,
    required this.maxZoom,
    required this.dataRange,
    required this.appliedMaxZoom,
  });
}
