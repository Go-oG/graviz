import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef PackRuntime<D> = TreeLayoutRuntime<D, PackLayoutAttr, NoneLayoutAttr>;

class PackLayout<D> extends TreeMapLayout<D, PackLayoutAttr> {
  final Fun2<D, double> valueFun;
  final Fun2<D, double>? radiusFun;
  late final Fun2<D, double> paddingFun;
  final Fun3<D, D, int>? sortFun;
  final int? randomSeed;

  PackLayout(
    this.valueFun, {
    this.radiusFun,
    this.sortFun,
    this.randomSeed = 0,
    Fun2<D, double>? paddingFun,
  }) {
    this.paddingFun =
        paddingFun ??
        (a) {
          return 3;
        };
  }

  @override
  PackLayoutAttr generateNodeAttr(TreeNode<D> node) => PackLayoutAttr();

  @override
  void onLayout(view, PackRuntime<D> layout, _) {
    final root = layout.data.root;
    if (root != null) {
      _layout(
        layout,
        root,
        view.size.center(Offset.zero),
        view.size.shortestSide,
      );
    }
  }

  @override
  void onLayoutChildren(
    CoreMarkView view,
    PackRuntime<D> dr,
    LayoutCallback ref,
    TreeNode<D> layoutNode,
    bool useParentSize,
  ) {
    final attr = dr[layoutNode];
    _layout(
      dr,
      layoutNode,
      useParentSize ? Offset(attr.x, attr.y) : view.size.center(Offset.zero),
      useParentSize ? attr.r * 2 : view.size.shortestSide,
    );
  }

  void _layout(
    PackRuntime<D> runtime,
    TreeNode<D> root,
    Offset center,
    double diameter,
  ) {
    if (!diameter.isFinite || diameter <= 0 || !center.isFinite) return;
    final random = m.Random(randomSeed);
    final rootAttr = runtime[root];
    final nodes = <TreeNode<D>>[root];
    final attrs = <PackLayoutAttr>[rootAttr];
    final groups =
        <
          ({
            PackLayoutAttr parent,
            List<PackLayoutAttr> children,
            double padding,
          })
        >[];
    final compare = sortFun;
    final fixed = radiusFun;
    var padded = false;
    for (var i = 0; i < nodes.length; i++) {
      final parent = nodes[i];
      final attr = attrs[i];
      if (parent.isLeaf) {
        if (i == 0) {
          attr.r = fixed != null
              ? _safeValue(fixed(parent.data))
              : m.sqrt(_safeValue(valueFun(parent.data)));
        }
        continue;
      }
      final padding = _safeValue(paddingFun(parent.data));
      if (padding > 0) padded = true;
      final children = parent.children;
      final order = List<int>.generate(
        children.length,
        (j) => j,
        growable: false,
      );
      List<double>? weights;
      if (children.length > 1) {
        if (compare != null) {
          order.sort((a, b) => compare(children[a].data, children[b].data));
        } else {
          final values = [
            for (final child in children) _safeValue(valueFun(child.data)),
          ];
          weights = values;
          order.sort(
            (a, b) => values[a] == values[b]
                ? a.compareTo(b)
                : values[b].compareTo(values[a]),
          );
        }
      }
      final group = <PackLayoutAttr>[];
      for (final j in order) {
        final child = children[j];
        final childAttr = runtime[child];
        if (child.isLeaf) {
          childAttr.r = fixed != null
              ? _safeValue(fixed(child.data))
              : m.sqrt(weights?[j] ?? _safeValue(valueFun(child.data)));
        } else {
          nodes.add(child);
          attrs.add(childAttr);
        }
        group.add(childAttr);
      }
      groups.add((parent: attr, children: group, padding: padding));
    }

    void pack(double scale) {
      for (var i = groups.length - 1; i >= 0; i--) {
        final group = groups[i];
        final padding = group.padding * scale;
        if (padding > 0) {
          for (final child in group.children) {
            child.r += padding;
          }
        }
        group.parent.r =
            Siblings._packSiblingsAttrs(group.children, random) + padding;
        if (padding > 0) {
          for (final child in group.children) {
            child.r = m.max(0.0, child.r - padding);
          }
        }
      }
    }

    pack(fixed == null ? 0 : 0.5);
    if (fixed == null && padded && rootAttr.r > 0) pack(rootAttr.r / diameter);
    final k = fixed != null
        ? 1.0
        : rootAttr.r > 0
        ? diameter / (2 * rootAttr.r)
        : 0.0;
    rootAttr
      ..x = center.dx
      ..y = center.dy
      ..r *= k;
    for (final group in groups) {
      for (final child in group.children) {
        child
          ..x = group.parent.x + k * child.x
          ..y = group.parent.y + k * child.y
          ..r *= k;
      }
    }
  }

  static double _safeValue(double v) => v.isFinite && v > 0 ? v : 0.0;

  @override
  bool get isDynamicLayout => false;

  @override
  bool get canDrillDown => true;
}

class PackCircle {
  double x;
  double y;
  double r;

  PackCircle(this.x, this.y, this.r);
}

class Enclose {
  static PackCircle _packEncloseCircles(List<PackCircle> pcs) {
    var i = 0;
    final n = pcs.length;
    if (n == 0) return PackCircle(0, 0, 0);
    var restarts = 0;
    var B = <PackCircle>[];
    PackCircle? e;
    while (i < n) {
      final pc = pcs[i];
      if (e != null && enclosesWeak(e, pc)) {
        i++;
      } else {
        // A roundoff-induced cycle must not stall a frame.
        if (++restarts > 8 * n + 16) return _fallback(pcs);
        B = extendBasis(B, pc);
        e = encloseBasis(B);
        i = 0;
      }
    }
    return e!;
  }

  static List<PackCircle> extendBasis(List<PackCircle> B, PackCircle pc) {
    final len = B.length;
    if (enclosesWeakAll(pc, B)) {
      return [pc];
    }

    // If we get here then B must have at least one shape.
    for (var i = 0; i < len; ++i) {
      final bi = B[i];
      if (enclosesNot(pc, bi) && enclosesWeakAll(encloseBasis2(bi, pc), B)) {
        return [bi, pc];
      }
    }

    // If we get here then B must have at least two elements.
    for (var i = 0; i < len - 1; ++i) {
      final bi = B[i];
      for (var j = i + 1; j < len; ++j) {
        final bj = B[j];
        if (enclosesNot(encloseBasis2(bi, bj), pc) &&
            enclosesNot(encloseBasis2(bi, pc), bj) &&
            enclosesNot(encloseBasis2(bj, pc), bi) &&
            enclosesWeakAll(encloseBasis3(bi, bj, pc), B)) {
          return [bi, bj, pc];
        }
      }
    }
    return [
      _fallback([...B, pc]),
    ];
  }

  static PackCircle _fallback(List<PackCircle> circles) {
    var result = encloseBasis1(circles.first);
    for (final circle in circles.skip(1)) {
      result = encloseBasis2(result, circle);
    }
    return result;
  }

  static bool enclosesNot(PackCircle a, PackCircle b) {
    final dr = a.r - b.r;
    if (dr < 0) return true;
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    return dr * dr < dx * dx + dy * dy;
  }

  static bool enclosesWeak(PackCircle a, PackCircle b) {
    double maxV = a.r > b.r ? a.r : b.r;
    if (maxV < 1.0) maxV = 1.0;
    final dr = a.r - b.r + maxV * 1e-9;
    if (dr <= 0) return false;
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    return dr * dr > dx * dx + dy * dy;
  }

  static bool enclosesWeakAll(PackCircle a, List<PackCircle> B) {
    for (var i = 0; i < B.length; ++i) {
      if (!enclosesWeak(a, B[i])) {
        return false;
      }
    }
    return true;
  }

  static PackCircle? encloseBasis(List<PackCircle> B) {
    switch (B.length) {
      case 1:
        return encloseBasis1(B[0]);
      case 2:
        return encloseBasis2(B[0], B[1]);
      case 3:
        return encloseBasis3(B[0], B[1], B[2]);
    }
    return null;
  }

  static PackCircle encloseBasis1(PackCircle a) {
    return PackCircle(a.x, a.y, a.r);
  }

  static PackCircle encloseBasis2(PackCircle a, PackCircle b) {
    final x1 = a.x;
    final y1 = a.y;
    final r1 = a.r;
    final x2 = b.x;
    final y2 = b.y;
    final r2 = b.r;
    final x21 = x2 - x1;
    final y21 = y2 - y1;
    final r21 = r2 - r1;
    final l = m.sqrt(x21 * x21 + y21 * y21);
    if (l <= r21.abs()) return encloseBasis1(r1 > r2 ? a : b);
    final invL = r21 / l;
    return PackCircle(
      (x1 + x2 + x21 * invL) * 0.5,
      (y1 + y2 + y21 * invL) * 0.5,
      (l + r1 + r2) * 0.5,
    );
  }

  static PackCircle encloseBasis3(PackCircle a, PackCircle b, PackCircle c) {
    final x1 = a.x;
    final y1 = a.y;
    final r1 = a.r;
    final x2 = b.x;
    final y2 = b.y;
    final r2 = b.r;
    final x3 = c.x;
    final y3 = c.y;
    final r3 = c.r;
    final a2 = x1 - x2;
    final a3 = x1 - x3;
    final b2 = y1 - y2;
    final b3 = y1 - y3;
    final c2 = r2 - r1;
    final c3 = r3 - r1;
    final d1 = x1 * x1 + y1 * y1 - r1 * r1;
    final d2 = d1 - x2 * x2 - y2 * y2 + r2 * r2;
    final d3 = d1 - x3 * x3 - y3 * y3 + r3 * r3;
    final ab = a3 * b2 - a2 * b3;
    PackCircle fallback() {
      final options = [
        _fallback([a, b, c]),
        _fallback([a, c, b]),
        _fallback([b, c, a]),
      ];
      return options.reduce((u, v) => u.r < v.r ? u : v);
    }

    final magnitude = m.max(a2 * a2 + b2 * b2, a3 * a3 + b3 * b3);
    if (ab.abs() <= 1e-12 * magnitude) return fallback();
    final xa = (b2 * d3 - b3 * d2) / (ab * 2) - x1;
    final xb = (b3 * c2 - b2 * c3) / ab;
    final ya = (a3 * d2 - a2 * d3) / (ab * 2) - y1;
    final yb = (a2 * c3 - a3 * c2) / ab;
    final A = xb * xb + yb * yb - 1;
    final B = 2 * (r1 + xa * xb + ya * yb);
    final C = xa * xa + ya * ya - r1 * r1;
    final discriminant = B * B - 4 * A * C;
    if (discriminant < -1e-12 * (B * B + (4 * A * C).abs())) return fallback();
    final sqrt = m.sqrt(m.max(0.0, discriminant));
    final double r;
    if (A.abs() <= 1e-12) {
      if (B == 0) return fallback();
      r = -C / B;
    } else {
      r = B < 0 ? 2 * C / (sqrt - B) : -(B + sqrt) / (2 * A);
    }
    final result = PackCircle(x1 + xa + xb * r, y1 + ya + yb * r, r);
    if (!r.isFinite ||
        !result.x.isFinite ||
        !result.y.isFinite ||
        !enclosesWeakAll(result, [a, b, c])) {
      return fallback();
    }
    return result;
  }

  static void shuffle(List array, m.Random random) {
    int m = array.length;
    while (m > 0) {
      final i = (random.nextDouble() * m--).toInt();
      final t = array[m];
      array[m] = array[i];
      array[i] = t;
    }
  }
}

class Siblings {
  static void _placeAttr(
    PackLayoutAttr bLR,
    PackLayoutAttr aLR,
    PackLayoutAttr cLR,
  ) {
    final dx = bLR.x - aLR.x;
    final dy = bLR.y - aLR.y;
    final d2 = dx * dx + dy * dy;
    if (d2 != 0.0) {
      var a2 = aLR.r + cLR.r;
      a2 *= a2;
      var b2 = bLR.r + cLR.r;
      b2 *= b2;
      if (a2 > b2) {
        final x = (d2 + b2 - a2) / (2.0 * d2);
        final under = b2 / d2 - x * x;
        final y = under > 0.0 ? m.sqrt(under) : 0.0;
        cLR.x = bLR.x - x * dx - y * dy;
        cLR.y = bLR.y - x * dy + y * dx;
      } else {
        final x = (d2 + a2 - b2) / (2.0 * d2);
        final under = a2 / d2 - x * x;
        final y = under > 0.0 ? m.sqrt(under) : 0.0;
        cLR.x = aLR.x + x * dx - y * dy;
        cLR.y = aLR.y + x * dy + y * dx;
      }
    } else {
      cLR.x = aLR.x + cLR.r;
      cLR.y = aLR.y;
    }
  }

  static bool _intersectsAttr(PackLayoutAttr aLR, PackLayoutAttr bLR) {
    final dr = aLR.r + bLR.r - 1e-6;
    if (dr <= 0.0) return false;
    final dx = bLR.x - aLR.x;
    final dy = bLR.y - aLR.y;
    return dr * dr > dx * dx + dy * dy;
  }

  static double _scoreAttr(_InnerNode node) {
    final aLR = node.attr;
    final bLR = node.next!.attr;
    final ab = aLR.r + bLR.r;
    if (ab == 0) return 0;
    final dx = (aLR.x * bLR.r + bLR.x * aLR.r) / ab;
    final dy = (aLR.y * bLR.r + bLR.y * aLR.r) / ab;
    return dx * dx + dy * dy;
  }

  static double _packSiblingsAttrs(
    List<PackLayoutAttr> attrs,
    m.Random random,
  ) {
    final n = attrs.length;
    if (n == 0) return 0.0;

    // A zero-radius front chain cannot place a later positive circle.
    if (attrs.any((a) => a.r == 0)) {
      for (final attr in attrs) {
        if (attr.r == 0) {
          attr.x = attr.y = 0;
        }
      }
      return _packSiblingsAttrs([
        for (final a in attrs)
          if (a.r > 0) a,
      ], random);
    }
    final anLR = attrs[0];
    anLR.x = 0.0;
    anLR.y = 0.0;
    if (n <= 1) return anLR.r;

    // Place the second circle.
    final bnLR = attrs[1];
    anLR.x = -bnLR.r;
    bnLR.x = anLR.r;
    bnLR.y = 0.0;
    if (n <= 2) return anLR.r + bnLR.r;

    // Place the third circle.
    final cnLR = attrs[2];
    _placeAttr(bnLR, anLR, cnLR);

    // Initialize the front-chain using the first three circles a, b and c.
    var a = _InnerNode(anLR);
    var b = _InnerNode(bnLR);
    var c = _InnerNode(cnLR);
    a.next = c.previous = b;
    b.next = a.previous = c;
    c.next = b.previous = a;

    // Attempt to place each remaining circle…
    pack:
    for (var i = 3; i < n; ++i) {
      final cAttr = attrs[i];
      _placeAttr(a.attr, b.attr, cAttr);
      var j = b.next!;
      var k = a.previous!;
      var sj = b.attr.r;
      var sk = a.attr.r;
      do {
        if (sj <= sk) {
          if (_intersectsAttr(j.attr, cAttr)) {
            b = j;
            a.next = b;
            b.previous = a;
            --i;
            continue pack;
          }
          sj += j.attr.r;
          j = j.next!;
        } else {
          if (_intersectsAttr(k.attr, cAttr)) {
            a = k;
            a.next = b;
            b.previous = a;
            --i;
            continue pack;
          }
          sk += k.attr.r;
          k = k.previous!;
        }
      } while (j != k.next);

      // Success! Insert the new circle c between a and b.
      c = _InnerNode(cAttr);
      c.previous = a;
      c.next = b;
      a.next = b.previous = b = c;

      // Compute the new closest circle pair to the centroid.
      var aa = _scoreAttr(a);
      var cur = c.next!;
      while (cur != b) {
        final ca = _scoreAttr(cur);
        if (ca < aa) {
          a = cur;
          aa = ca;
        }
        cur = cur.next!;
      }
      b = a.next!;
    }

    // Compute the enclosing circle of the front chain.
    final ba = b.attr;
    final pcs = <PackCircle>[PackCircle(ba.x, ba.y, ba.r)];
    var cur = b.next!;
    while (cur != b) {
      final ca = cur.attr;
      pcs.add(PackCircle(ca.x, ca.y, ca.r));
      cur = cur.next!;
    }

    Enclose.shuffle(pcs, random);
    final cr = Enclose._packEncloseCircles(pcs);
    // Translate the circles to put the enclosing circle around the origin.
    final cx = cr.x;
    final cy = cr.y;
    for (var i = 0; i < n; ++i) {
      final tmpLR = attrs[i];
      tmpLR.x -= cx;
      tmpLR.y -= cy;
    }
    return cr.r;
  }
}

final class _InnerNode {
  final PackLayoutAttr attr;
  _InnerNode? next;
  _InnerNode? previous;

  _InnerNode(this.attr);
}

class PackLayoutAttr extends CircleLayoutAttr {
  @override
  Shape toShape(view, element, shapeType, lineStyle, List<double> dash) {
    final Offset c = view.convert(normalizedX, normalizedY);
    return CircleShape(center: c, radius: r, dash: dash);
  }
}
