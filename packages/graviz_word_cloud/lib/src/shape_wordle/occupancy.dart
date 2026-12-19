import 'dart:math' as math;
import 'dart:typed_data';

import '../engine/model.dart';
import 'distance_field.dart';
import 'word_box.dart';

/// 记录每个像素向右连续可用的长度
/// 一个水平线段只需一次查表
/// 形状外部、孔洞和已放置的文字都视为不可用
final class Occupancy {
  final ShapeField field;
  final int padding;
  final Int32List _free;

  Occupancy(this.field, this.padding)
    : _free = Int32List(field.distance.length) {
    for (var i = _free.length - 2; i >= 0; i--) {
      if (field.distance[i] > 0) _free[i] = _free[i + 1] + 1;
    }
  }

  WordLayoutItem? place(
    WordBox box,
    List<int> centers,
    List<InkRun>? glyph, {
    double offset = 0,
  }) {
    final w = box.width, h = box.height;
    final s = field.stride;
    final dx = (w - 1) ~/ 2, dy = (h - 1) ~/ 2;
    final startIndex = (centers.length * offset).floor();
    search:
    for (var i = 0; i < centers.length; i++) {
      final p = centers[(startIndex + i) % centers.length];
      final x = field.xOf(p) - dx, y = field.yOf(p) - dy;
      if (x < 0 || y < 0 || x + w > field.width || y + h > field.height) {
        continue;
      }
      final start = field.index(x, y);
      if (glyph == null) {
        if (_free[start + dy * s] < w) continue;
        for (var i = 0; i < h; i++) {
          if (_free[start + i * s] < w) continue search;
        }
        _block(x, y, w, h);
      } else {
        for (final run in glyph) {
          if (_free[start + run.y * s + run.x] < run.length) continue search;
        }
        for (final run in glyph) {
          _block(x + run.x, y + run.y, run.length, 1);
        }
      }
      return box.item(x: x, y: y);
    }
    return null;
  }

  void _block(int x, int y, int width, int height) {
    final left = math.max(0, x - padding);
    final right = math.min(field.width, x + width + padding);
    final bottom = math.min(field.height, y + height + padding);
    for (var row = math.max(0, y - padding); row < bottom; row++) {
      final start = field.index(left, row);
      _free.fillRange(start, start + right - left, 0);
      // 只更新新区间左侧受影响的连续空白段
      for (var i = start - 1; _free[i] > start - i; i--) {
        _free[i] = start - i;
      }
    }
  }
}
