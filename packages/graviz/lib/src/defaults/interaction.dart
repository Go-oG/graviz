import 'package:graviz/graviz.dart';

/// 常用图表交互组合预设
abstract final class Interactions {
  /// 高亮 + 提示框（最常见组合）
  static List<Interaction> basic({
    bool shared = true,
    Crosshair crosshair = Crosshair.none,
    bool clickLock = false,
    bool activeMarker = false,
  }) => [
    ElementHighlight(),
    TooltipInteraction(
      shared: shared,
      crosshair: crosshair,
      clickLock: clickLock,
      activeMarker: activeMarker,
    ),
  ];

  /// 仅提示框
  static List<Interaction> tooltip({
    bool shared = true,
    Crosshair crosshair = Crosshair.none,
    bool clickLock = false,
    bool activeMarker = false,
  }) => [
    TooltipInteraction(
      shared: shared,
      crosshair: crosshair,
      clickLock: clickLock,
      activeMarker: activeMarker,
    ),
  ];

  /// 坐标系缩放 + 平移
  static List<Interaction> zoomPan({
    bool x = true,
    bool y = false,
    double? maxZoom,
    void Function(CoordZoomChange change)? onZoomChange,
  }) => [
    CoordZoomInteraction(enableX: x, enableY: y, maxZoom: maxZoom, onZoomChange: onZoomChange),
    CoordPanInteraction(enableXDrag: x, enableYDrag: y),
  ];

  /// 禁用所有交互
  static const List<Interaction> none = [];
}
