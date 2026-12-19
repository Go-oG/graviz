import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

/// 提示点和拖动手柄共用画布坐标，不参与图层命中和比例尺推断
class MarkerPainter extends CustomPainter {
  final List<InteractionMarker> markers;
  final Offset offset;

  MarkerPainter(this.markers, {this.offset = Offset.zero});

  @override
  void paint(Canvas canvas, Size size) {
    for (final marker in markers) {
      final center = marker.center + offset;
      final style = marker.style;
      final rect = Rect.fromCircle(center: center, radius: marker.radius);
      if (style.canDrawArea) {
        canvas.drawCircle(center, marker.radius, style.asPaint(false, shader: style.fillGradient?.createShader(rect)));
      }
      if (style.canDrawStroke) {
        canvas.drawCircle(center, marker.radius, style.asPaint(true, shader: style.strokeGradient?.createShader(rect)));
      }
    }
  }

  @override
  bool shouldRepaint(MarkerPainter oldDelegate) => offset != oldDelegate.offset || markers != oldDelegate.markers;
}
