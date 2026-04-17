import 'dart:math' as m;
import 'dart:typed_data';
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

  PackLayout(this.valueFun, {this.radiusFun, this.sortFun, this.randomSeed = 0, Fun2<D, double>? paddingFun}) {
    this.paddingFun =
        paddingFun ??
        (a) {
          return 3;
        };
  }

  Fun2<TreeNode<D>, VisitResult> _radiusLeaf(PackRuntime<D> layout, Fun2<D, double> radiusFun) {
    return (TreeNode<D> node) {
      if (node.isNotChildren) {
        final radius = radiusFun.call(node.data);
        layout[node].r = radius.isFinite && radius > 0 ? radius : 0.0;
      }
      return VisitResult.continueVisit;
    };
  }

  void _packChildren(
    PackRuntime<D> layout,
    TreeNode<D> root,
    Fun2<D, num>? paddingFun,
    double k,
    m.Random random,
  ) {
    final scale = k.isFinite && k > 0 ? k : 0.0;
    root.visitAfter((node) {
      final children = node.children;
      final n = children.length;
      if (n == 0) return VisitResult.continueVisit;

      double r = 0.0;
      if (paddingFun != null && scale > 0.0) {
        final rawPadding = paddingFun(node.data).toDouble();
        if (rawPadding.isFinite && rawPadding > 0.0) {
          r = rawPadding * scale;
        }
      }

      final attrs = List<PackLayoutAttr>.generate(n, (i) => layout[children[i]], growable: false);
      if (r != 0.0) {
        for (var i = 0; i < n; ++i) {
          attrs[i].r += r;
        }
      }
      final e = Siblings._packSiblingsAttrs(attrs, random);
      if (r != 0.0) {
        for (var i = 0; i < n; ++i) {
          attrs[i].r -= r;
        }
      }
      layout[node].r = e + r;
      return VisitResult.continueVisit;
    });
  }

  void _translateChildren(PackRuntime<D> layout, TreeNode<D> root, double k) {
    root.visitBefore((node) {
      final lr = layout[node];
      lr.r *= k;
      final parent = node.parent;
      if (parent != null) {
        final pr = layout[parent];
        lr.x = pr.x + k * lr.x;
        lr.y = pr.y + k * lr.y;
      }
      return VisitResult.continueVisit;
    });
  }

  @override
  PackLayoutAttr generateNodeAttr(TreeNode<D> node) => PackLayoutAttr();

  @override
  void onLayout(view, PackRuntime<D> layout, _) {
    final size = view.size;
    final width = size.width;
    final height = size.height;
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      return;
    }

    final TreeNode<D>? root = layout.data.root;
    if (root == null) {
      return;
    }

    final double shortSide = m.min(width, height);
    if (shortSide <= 0) return;
    final random = randomSeed == null ? m.Random() : m.Random(randomSeed);
    final rootLR = layout[root];
    rootLR.x = width / 2;
    rootLR.y = height / 2;
    if (radiusFun != null) {
      _sortTree(layout.data, root);
      root.visitBefore(_radiusLeaf(layout, radiusFun!));
      _packChildren(layout, root, paddingFun, 0.5, random);
      _translateChildren(layout, root, 1.0);
    } else {
      _initSortAndLeafRadii(layout.data, root, layout);
      _packChildren(layout, root, null, 1.0, random);
      _packChildren(layout, root, paddingFun, rootLR.r / shortSide, random);
      final rootRadius = rootLR.r;
      if (!rootRadius.isFinite || rootRadius <= 0) {
        _translateChildren(layout, root, 0.0);
        return;
      }
      _translateChildren(layout, root, shortSide / (2 * rootRadius));
    }
  }

  static double _safeValue(double v) => v.isFinite && v > 0 ? v : 0.0;

  void _sortTree(Tree<D> tree, TreeNode<D> root) {
    if (sortFun != null) {
      tree.sortSubtree(root.data, (a, b) => sortFun!(a.data, b.data));
      return;
    }
    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = node.children;
      final count = children.length;
      if (count == 0) continue;
      if (count > 1) {
        final vals = Float64List(count);
        for (var i = 0; i < count; i++) {
          vals[i] = _safeValue(valueFun(children[i].data));
        }
        _sortChildrenDesc(children, vals);
      }
      for (var i = count - 1; i >= 0; i--) {
        if (children[i].hasChildren) stack.add(children[i]);
      }
    }
  }

  void _initSortAndLeafRadii(Tree<D> tree, TreeNode<D> root, PackRuntime<D> layout) {
    if (sortFun != null) {
      tree.sortSubtree(root.data, (a, b) => sortFun!(a.data, b.data));
      final stack = <TreeNode<D>>[root];
      while (stack.isNotEmpty) {
        final node = stack.removeLast();
        final children = node.children;
        if (children.isEmpty) {
          final v = _safeValue(valueFun(node.data));
          layout[node].r = v > 0.0 ? m.sqrt(v) : 0.0;
        } else {
          for (var i = children.length - 1; i >= 0; i--) {
            stack.add(children[i]);
          }
        }
      }
      return;
    }

    // 单遍完成每个父节点的子节点降序排序与叶节点初始半径计算，零 HashMap 分配
    if (root.isNotChildren) {
      final v = _safeValue(valueFun(root.data));
      layout[root].r = v > 0.0 ? m.sqrt(v) : 0.0;
      return;
    }
    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = node.children;
      final count = children.length;
      if (count == 1) {
        final child = children[0];
        if (child.isNotChildren) {
          final v = _safeValue(valueFun(child.data));
          layout[child].r = v > 0.0 ? m.sqrt(v) : 0.0;
        } else {
          stack.add(child);
        }
        continue;
      }
      final vals = Float64List(count);
      for (var i = 0; i < count; i++) {
        final child = children[i];
        final v = _safeValue(valueFun(child.data));
        vals[i] = v;
        if (child.isNotChildren) {
          layout[child].r = v > 0.0 ? m.sqrt(v) : 0.0;
        }
      }
      _sortChildrenDesc(children, vals);
      for (var i = count - 1; i >= 0; i--) {
        final child = children[i];
        if (child.hasChildren) stack.add(child);
      }
    }
  }

  static void _sortChildrenDesc<T>(List<TreeNode<T>> children, Float64List vals) {
    final count = children.length;
    if (count <= 16) {
      for (var i = 1; i < count; i++) {
        final keyNode = children[i];
        final keyVal = vals[i];
        var j = i - 1;
        while (j >= 0 && vals[j] < keyVal) {
          children[j + 1] = children[j];
          vals[j + 1] = vals[j];
          j--;
        }
        children[j + 1] = keyNode;
        vals[j + 1] = keyVal;
      }
      return;
    }
    final indices = List<int>.generate(count, (i) => i, growable: false)
      ..sort((a, b) => vals[b].compareTo(vals[a]));
    final orig = List<TreeNode<T>>.of(children, growable: false);
    for (var i = 0; i < count; i++) {
      children[i] = orig[indices[i]];
    }
  }

  @override
  void onLayoutChildren(
    CoreMarkView view,
    TreeLayoutRuntime<D, CircleLayoutAttr, NoneLayoutAttr> dr,
    LayoutCallback ref,
    TreeNode<D> layoutNode,
    bool useParentSize,
  ) {}

  @override
  bool get isDynamicLayout => false;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;
}

class PackCircle {
  double x;
  double y;
  double r;

  PackCircle(this.x, this.y, this.r);
}

class Enclose {
  static PackCircle packEncloseRandom<D>(PackRuntime<D> layout, List<TreeNode<D>> circles, m.Random random) {
    shuffle(circles, random);
    final n = circles.length;
    final pcs = List<PackCircle>.generate(n, (i) {
      final pLR = layout[circles[i]];
      return PackCircle(pLR.x, pLR.y, pLR.r);
    }, growable: false);
    return _packEncloseCircles(pcs);
  }

  static PackCircle _packEncloseCircles(List<PackCircle> pcs) {
    var i = 0;
    final n = pcs.length;
    var B = <PackCircle>[];
    PackCircle? e;
    while (i < n) {
      final pc = pcs[i];
      if (e != null && enclosesWeak(e, pc)) {
        i++;
      } else {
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
    // If we get here then something is very wrong.
    throw '异常';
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
    final invL = r21 / l;
    return PackCircle((x1 + x2 + x21 * invL) * 0.5, (y1 + y2 + y21 * invL) * 0.5, (l + r1 + r2) * 0.5);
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
    final xa = (b2 * d3 - b3 * d2) / (ab * 2) - x1;
    final xb = (b3 * c2 - b2 * c3) / ab;
    final ya = (a3 * d2 - a2 * d3) / (ab * 2) - y1;
    final yb = (a2 * c3 - a3 * c2) / ab;
    final A = xb * xb + yb * yb - 1;
    final B = 2 * (r1 + xa * xb + ya * yb);
    final C = xa * xa + ya * ya - r1 * r1;
    final r = -(A.abs() > 1e-6 ? (B + m.sqrt(B * B - 4 * A * C)) / (2 * A) : C / B);
    return PackCircle(x1 + xa + xb * r, y1 + ya + yb * r, r);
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
  static List<TreeNode<D>> siblings<D>(PackRuntime<D> layout, List<TreeNode<D>> circles) {
    packSiblingsRandom(layout, circles, m.Random());
    return circles;
  }

  static void _placeAttr(PackLayoutAttr bLR, PackLayoutAttr aLR, PackLayoutAttr cLR) {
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
    final dx = (aLR.x * bLR.r + bLR.x * aLR.r) / ab;
    final dy = (aLR.y * bLR.r + bLR.y * aLR.r) / ab;
    return dx * dx + dy * dy;
  }

  static num packSiblingsRandom<D>(PackRuntime<D> layout, List<TreeNode<D>> circles, m.Random random) {
    final n = circles.length;
    if (n == 0) return 0.0;
    final attrs = List<PackLayoutAttr>.generate(n, (i) => layout[circles[i]], growable: false);
    return _packSiblingsAttrs(attrs, random);
  }

  static double _packSiblingsAttrs(List<PackLayoutAttr> attrs, m.Random random) {
    final n = attrs.length;
    if (n == 0) return 0.0;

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
