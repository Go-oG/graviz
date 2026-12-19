import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'hex.dart';
import 'hex_bin.dart';

const double _sqrt3 = 1.7320508075688772;

Offset _hexCenter(Hex hex, double radius, bool flat) {
  if (flat) {
    return Offset(
      (1.5 * hex.q) * radius,
      (_sqrt3 / 2 * hex.q + _sqrt3 * hex.r) * radius,
    );
  }
  return Offset(
    (_sqrt3 * hex.q + _sqrt3 / 2 * hex.r) * radius,
    (1.5 * hex.r) * radius,
  );
}

Offset _computeZeroCenterForHexes(Iterable<Hex> hexes, HexbinParams params) {
  final target = Offset(
    params.center.dx * params.width,
    params.center.dy * params.height,
  );
  final iterator = hexes.iterator;
  if (!iterator.moveNext()) {
    return target;
  }

  final halfWidth = params.flat ? params.radius : _sqrt3 / 2 * params.radius;
  final halfHeight = params.flat ? _sqrt3 / 2 * params.radius : params.radius;
  final firstCenter = _hexCenter(iterator.current, params.radius, params.flat);
  var minX = firstCenter.dx - halfWidth;
  var maxX = firstCenter.dx + halfWidth;
  var minY = firstCenter.dy - halfHeight;
  var maxY = firstCenter.dy + halfHeight;

  while (iterator.moveNext()) {
    final center = _hexCenter(iterator.current, params.radius, params.flat);
    minX = m.min(minX, center.dx - halfWidth);
    maxX = m.max(maxX, center.dx + halfWidth);
    minY = m.min(minY, center.dy - halfHeight);
    maxY = m.max(maxY, center.dy + halfHeight);
  }

  return Offset(target.dx - (minX + maxX) / 2, target.dy - (minY + maxY) / 2);
}

int _capacityOfHexagons(int level) =>
    level <= 0 ? 1 : 1 + 3 * level * (level + 1);

int _capacityOfTriangle(int level) => level <= 0 ? 0 : level * (level + 1) ~/ 2;

class HexagonsLayout<D> extends HexBinLayout<D> {
  final int ringStartIndex;
  final bool clockwise;

  HexagonsLayout({
    this.ringStartIndex = 4,
    this.clockwise = true,
    super.center,
    super.flat,
    super.ignoreNull,
    super.radius,
  }) : assert(ringStartIndex >= 0 && ringStartIndex < 6);

  @override
  Map<Vertex<D>, Hex> onLayoutPosition(
    HexbinRuntime<D> layout,
    AnimationType type,
    HexbinParams params,
  ) {
    final List<Vertex<D>> data = layout.data.vertexIterator.toList();
    int level = computeMinLevel(data.length);
    List<Hex> hexList = hexagons(level);

    Map<Vertex<D>, Hex> resultMap = {};
    data.each((node, i) {
      resultMap[node] = hexList[i];
    });
    return resultMap;
  }

  ///计算将给定count数的节点放置完需要的最小层数
  ///例如等差数列前 N项和公式 和 一元二次方程求根公式计算
  int computeMinLevel(int nodeCount) {
    if (nodeCount <= 1) {
      return 0;
    }

    var level = ((m.sqrt(12 * nodeCount - 3) - 3) / 6).floor();
    while (_capacityOfHexagons(level) < nodeCount) {
      level++;
    }
    while (level > 0 && _capacityOfHexagons(level - 1) >= nodeCount) {
      level--;
    }
    return level;
  }

  List<Hex> hexagons(int level) {
    List<Hex> hexList = [];
    Hex centerHex = Hex(0, 0, 0);
    hexList.add(centerHex);
    for (int k = 1; k <= level; k++) {
      hexList.addAll(centerHex.ring(k, ringStartIndex, clockwise));
    }
    return hexList;
  }
}

///平行四边形布局
class HexParallelLayout<D> extends HexBinLayout<D> {
  static const int typeQR = 0;
  static const int typeSQ = 1;
  static const int typeRS = 2;

  final int type;

  int _row = 0;
  int _col = 0;
  List<Hex> _lastHexes = const [];

  HexParallelLayout({
    this.type = typeQR,
    super.center,
    super.flat,
    super.ignoreNull,
    super.radius,
  }) : assert(type >= typeQR && type <= typeRS);

  @override
  Map<Vertex<D>, Hex> onLayoutPosition(
    HexbinRuntime<D> layout,
    AnimationType type,
    HexbinParams params,
  ) {
    final List<Vertex<D>> data = layout.data.vertexIterator.toList();
    if (data.isEmpty) {
      _row = 1;
      _col = 1;
      _lastHexes = const [];
      return {};
    }
    _row = computeRow(data.length);
    if (_row <= 0) {
      _row = 1;
    }
    _col = data.length ~/ _row;
    if (_row * _col < data.length) {
      _col += 1;
    }
    final rowRange = _centeredRange(_row);
    final colRange = _centeredRange(_col);
    final hexList = parallelograms(rowRange, colRange);
    _lastHexes = hexList.take(data.length).toList(growable: false);
    return data.keyMap((e, i) => _lastHexes[i]);
  }

  @override
  Offset zeroPosition(HexbinParams params) {
    if (_lastHexes.isEmpty) {
      return super.zeroPosition(params);
    }
    return _computeZeroCenterForHexes(_lastHexes, params);
  }

  int computeRow(int nodeSize) {
    if (nodeSize <= 0) {
      return 1;
    }
    int sq = m.sqrt(nodeSize).floor();
    if (sq * sq >= nodeSize) {
      return sq;
    }
    return sq + 1;
  }

  Pair<int, int> _centeredRange(int count) {
    if (count <= 1) {
      return Pair(0, 0);
    }
    final start = -(count ~/ 2);
    return Pair(start, start + count - 1);
  }

  List<Hex> parallelograms(Pair<int, int> p1, Pair<int, int> p2) {
    List<Hex> hexList = [];
    for (int i = p1.first; i <= p1.second; i++) {
      for (int j = p2.first; j <= p2.second; j++) {
        if (type == typeQR) {
          hexList.add(Hex(i, j, -i - j));
        } else if (type == typeSQ) {
          hexList.add(Hex(j, -i - j, i));
        } else {
          hexList.add(Hex(-i - j, i, j));
        }
      }
    }
    return hexList;
  }
}

///矩形布局
///建议将 [rowFirst] 和[flat] 设置为不同的值
class HexRectLayout<D> extends HexBinLayout<D> {
  ///是否为行优先
  final bool rowFirst;

  ///是否偶数行缩进
  final bool evenLineIndent;

  ///每行或每列最大值
  final int? maxCount;
  final int? minCount;

  int _row = 0;
  int _col = 0;
  List<Hex> _lastHexes = const [];

  HexRectLayout({
    this.rowFirst = false,
    this.evenLineIndent = true,
    this.maxCount,
    this.minCount,
    super.center,
    super.flat,
    super.ignoreNull,
    super.radius,
  });

  @override
  Map<Vertex<D>, Hex> onLayoutPosition(
    HexbinRuntime<D> layout,
    AnimationType type,
    HexbinParams params,
  ) {
    final List<Vertex<D>> data = layout.data.vertexIterator.toList();
    final Map<Vertex<D>, Hex> resultMap = {};
    var width = params.width;
    var height = params.height;
    var radius = params.radius;
    var flat = params.flat;
    List<int> tl = computeRowAndCol(data.length, width, height, radius, flat);
    _row = tl[0];
    _col = tl[1];
    final hexList = _offsetHexes(_row, _col, flat).toList(growable: false);
    _lastHexes = hexList.take(data.length).toList(growable: false);
    data.each((node, i) {
      resultMap[node] = _lastHexes[i];
    });
    return resultMap;
  }

  ///该方法在onLayout之后执行
  @override
  Offset zeroPosition(HexbinParams params) {
    if (_lastHexes.isEmpty) {
      return super.zeroPosition(params);
    }
    return _computeZeroCenterForHexes(_lastHexes, params);
  }

  List<int> computeRowAndCol(
    int nodeCount,
    num width,
    num height,
    num radius,
    bool flat,
  ) {
    int row;
    int col;
    final safeRadius = radius <= 0 ? 1 : radius;
    final hexWidth = flat ? safeRadius * 2 : safeRadius * _sqrt3;
    final hexHeight = flat ? safeRadius * _sqrt3 : safeRadius * 2;
    final xPitch = flat ? safeRadius * 1.5 : safeRadius * _sqrt3;
    final yPitch = flat ? safeRadius * _sqrt3 : safeRadius * 1.5;
    if (rowFirst) {
      //行优先
      col = _limitCount(_countBySpan(width, hexWidth, xPitch));
      row = _ceilDiv(nodeCount, col);
    } else {
      //列优先
      row = _limitCount(_countBySpan(height, hexHeight, yPitch));
      col = _ceilDiv(nodeCount, row);
    }
    if (row <= 0) {
      row = 1;
    }
    if (col <= 0) {
      col = 1;
    }
    return [row, col];
  }

  int _ceilDiv(int value, int divisor) {
    if (value <= 0) {
      return 1;
    }
    return (value + divisor - 1) ~/ divisor;
  }

  int _countBySpan(num span, num itemSize, num pitch) {
    if (span <= 0 || itemSize <= 0 || pitch <= 0) {
      return 1;
    }
    if (span <= itemSize) {
      return 1;
    }
    return ((span - itemSize) ~/ pitch) + 1;
  }

  int _limitCount(int value) {
    var result = value;
    if (minCount != null && result < minCount!) {
      result = minCount!;
    }
    if (maxCount != null && result > maxCount!) {
      result = maxCount!;
    }
    return result <= 0 ? 1 : result;
  }

  Iterable<Hex> _offsetHexes(int row, int col, bool flat) sync* {
    if (rowFirst) {
      for (int i = 0; i < row; i++) {
        for (int j = 0; j < col; j++) {
          yield Hex.offsetCoordToHexCoord(
            i,
            j,
            flat: flat,
            evenLineIndent: evenLineIndent,
          );
        }
      }
      return;
    }

    for (int i = 0; i < col; i++) {
      for (int j = 0; j < row; j++) {
        yield Hex.offsetCoordToHexCoord(
          j,
          i,
          flat: flat,
          evenLineIndent: evenLineIndent,
        );
      }
    }
  }
}

///三角形布局
///将忽略 flat
class HexTriangleLayout<D> extends HexBinLayout<D> {
  final Direction direction;

  HexTriangleLayout({
    this.direction = Direction.ttb,
    super.center,
    super.flat,
    super.ignoreNull,
    super.radius,
  });

  int _level = 0;
  List<Hex> _lastHexes = const [];

  bool checkFlat() {
    final direction = _normalizeDir();
    return !(direction == Direction.ttb || direction == Direction.btt);
  }

  @override
  Map<Vertex<D>, Hex> onLayoutPosition(
    HexbinRuntime<D> layout,
    AnimationType type,
    HexbinParams params,
  ) {
    final List<Vertex<D>> data = layout.data.vertexIterator.toList();
    params.flat = checkFlat();
    final direction = _normalizeDir();
    _level = computeLevel(data.length);
    List<Hex> hexList = triangle(_level, direction);
    _lastHexes = hexList.take(data.length).toList(growable: false);

    return data.keyMap((e, i) => _lastHexes[i]);
  }

  @override
  Offset zeroPosition(HexbinParams params) {
    if (_lastHexes.isEmpty) {
      return super.zeroPosition(params);
    }
    return _computeZeroCenterForHexes(_lastHexes, params);
  }

  List<Hex> triangle(int levelCount, Direction direction) {
    List<Hex> hexList = [];
    if (direction == Direction.ttb) {
      for (int i = 0; i < levelCount; i++) {
        int s = levelCount - i - 1;
        int e = s + i;
        for (int j = s; j <= e; j++) {
          var q = j - levelCount + 1;
          var r = i;
          hexList.add(Hex(q, r, -q - r));
        }
      }
      return hexList;
    }

    if (direction == Direction.btt) {
      for (int r = levelCount - 1; r >= 0; r--) {
        for (int q = 0; q < levelCount - r; q++) {
          var t = r - (levelCount - 1);
          hexList.add(Hex(q, t, -q - t));
        }
      }
      return hexList;
    }

    if (direction == Direction.ltr) {
      for (int q = 0; q < levelCount; q++) {
        int e = -q;
        int s = -2 * q;
        for (int r = e; r >= s; r--) {
          var t = -q - r - q;
          Hex hex = Hex(q, t, -q - t);
          hexList.add(hex);
        }
      }
      return hexList;
    }

    if (direction == Direction.rtl) {
      for (int q = levelCount - 1; q >= 0; q--) {
        var t = q - levelCount + 1;
        int s = 0;
        int e = s + levelCount - q - 1;
        for (int r = s; r <= e; r++) {
          hexList.add(Hex(t, r, -t - r));
        }
      }
      return hexList;
    }

    return hexList;
  }

  ///计算当采用三角形排列时需要的层数
  int computeLevel(int nodeCount) {
    if (nodeCount <= 0) {
      return 0;
    }

    var level = ((m.sqrt(8 * nodeCount + 1) - 1) / 2).floor();
    while (_capacityOfTriangle(level) < nodeCount) {
      level++;
    }
    while (level > 0 && _capacityOfTriangle(level - 1) >= nodeCount) {
      level--;
    }
    return level;
  }

  Direction _normalizeDir() {
    if (direction == Direction.v) {
      return Direction.ttb;
    }
    if (direction == Direction.h) {
      return Direction.ltr;
    }
    return direction;
  }
}
