import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

void fitRect2Attrs({
  required List<Rect2LayoutAttr> attrs,
  required Size viewSize,
  required TreeFitMode fitMode,
  double padding = 0,
}) {
  if (attrs.isEmpty) return;

  var left = double.infinity;
  var right = double.negativeInfinity;
  var top = double.infinity;
  var bottom = double.negativeInfinity;
  for (var i = 0; i < attrs.length; i++) {
    final attr = attrs[i];
    final hw = attr.width * 0.5;
    final hh = attr.height * 0.5;
    final l = attr.x - hw;
    final r = attr.x + hw;
    final t = attr.y - hh;
    final b = attr.y + hh;
    if (l < left) left = l;
    if (r > right) right = r;
    if (t < top) top = t;
    if (b > bottom) bottom = b;
  }
  if (!left.isFinite || !right.isFinite || !top.isFinite || !bottom.isFinite) {
    return;
  }

  final pad = padding < 0 ? 0.0 : padding;
  final spanW = math.max(1e-9, right - left);
  final spanH = math.max(1e-9, bottom - top);
  final availW = math.max(0.0, viewSize.width - 2 * pad);
  final availH = math.max(0.0, viewSize.height - 2 * pad);

  var sx = 1.0;
  var sy = 1.0;
  switch (fitMode) {
    case TreeFitMode.stretch:
      sx = availW / spanW;
      sy = availH / spanH;
      break;
    case TreeFitMode.contain:
      final s = math.min(availW / spanW, availH / spanH);
      sx = s;
      sy = s;
      break;
    case TreeFitMode.none:
      break;
  }

  final usedW = spanW * sx;
  final usedH = spanH * sy;
  final offX = pad + (availW - usedW) / 2.0 - left * sx;
  final offY = pad + (availH - usedH) / 2.0 - top * sy;

  for (var i = 0; i < attrs.length; i++) {
    final attr = attrs[i];
    attr.x = attr.x * sx + offX;
    attr.y = attr.y * sy + offY;
    attr.width *= sx;
    attr.height *= sy;
  }
}
