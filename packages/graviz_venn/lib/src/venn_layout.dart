import 'dart:math';
import 'dart:ui';

import 'package:d_util/d_util.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'conjugate_gradient.dart';
import 'model.dart';
import 'nelder_mead.dart';
import 'venn_util.dart';

const _kSmall = 1e-10;

final class VennLayout {
  final VennConfig config;

  VennLayout(this.config);

  List<VennResult> layout(
    List<VennData> dataList,
    double width,
    double height,
    double padding,
  ) {
    if (dataList.isEmpty) {
      return [];
    }

    bool normalize = true;
    double orientation = pi / 2;
    Comparator<VennCircle>? orientationOrder;
    bool scaleToFit = true;
    bool symmetricalTextCentre = false;

    Map<String, VennCircle> solution = _venn(dataList);
    if (normalize) {
      solution = _normalizeSolution(solution, orientation, orientationOrder);
    }
    final circles = _scaleSolution(
      solution,
      width,
      height,
      padding,
      scaleToFit,
    );
    final textCentres = computeTextCentres(
      circles,
      dataList,
      symmetricalTextCentre,
    );
    final circleLookup = <String, VennCircle>{};
    for (var e in circles.entries) {
      final v = e.value;
      circleLookup[e.key] = VennCircle(v.x, v.y, v.radius);
    }

    return dataList.map((data) {
      final circles = data.sets.map((s) => circleLookup[s]!).toList();
      final arcs = _intersectionAreaArcs(circles);
      return VennResult(
        data: data,
        textCenter: textCentres[data.sets]!,
        arcs: arcs,
        circles: circles,
      );
    }).toList();
  }

  Map<String, VennCircle> _venn(List<VennData> dataList) {
    final initialLayout = config.initialLayout ?? _bestInitialLayout;
    final loss = config.lossFunction ?? _lossFunction;
    dataList = _addMissingAreas(dataList);
    Map<String, VennCircle> circles = initialLayout(dataList);
    List<double> initial = [];
    List<String> setIds = [];
    for (var entry in circles.entries) {
      final v = entry.value;
      initial.add(v.x);
      initial.add(v.y);
      setIds.add(entry.key);
    }
    var solution = NelderMead.nelderMead(
      (values) {
        Map<String, Venn> current = {};
        for (var i = 0; i < setIds.length; ++i) {
          final setId = setIds[i];
          current[setId] = Venn.of(
            x: values[2 * i],
            y: values[2 * i + 1],
            radius: circles[setId]!.radius,
          );
        }
        return loss(current, dataList);
      },
      initial,
      config,
    );
    var positions = solution.x;
    for (var i = 0; i < setIds.length; ++i) {
      final setId = setIds[i];
      circles[setId]!.x = positions[2 * i];
      circles[setId]!.y = positions[2 * i + 1];
    }
    return circles;
  }

  double _distanceFromIntersectArea(double r1, double r2, double overlap) {
    if (min(r1, r2) * min(r1, r2) * pi <= overlap + _kSmall) {
      return (r1 - r2).abs();
    }
    return VennUtil.bisect(
      (distance) {
        return VennUtil.circleOverlap(r1, r2, distance) - overlap;
      },
      0,
      r1 + r2,
      config,
    );
  }

  List<VennData> _addMissingAreas(List<VennData> dataList) {
    dataList = List.from(dataList);
    List<String> ids = [];
    Map<Pair, bool> pairs = {};
    String a, b;
    for (int i = 0; i < dataList.length; ++i) {
      var area = dataList[i];
      if (area.sets.length == 1) {
        ids.add(area.sets[0]);
      } else if (area.sets.length == 2) {
        a = area.sets[0];
        b = area.sets[1];
        pairs[Pair(a, b)] = true;
        pairs[Pair(b, a)] = true;
      }
    }
    ids.sort((a, b) => a.compareTo(b));
    for (int i = 0; i < ids.length; ++i) {
      a = ids[i];
      for (int j = i + 1; j < ids.length; ++j) {
        b = ids[j];
        if (!pairs.containsKey(Pair(a, b))) {
          dataList.add(VennData(sets: [a, b], size: 0));
        }
      }
    }

    return dataList;
  }

  (List<List<double>> dis, List<List<double>> cons) _getDistanceMatrices(
    List<VennData> dataList,
    List<VennData> sets,
    Map<String, int> setIds,
  ) {
    List<List<double>> distances = VennUtil.zerosM(sets.length, sets.length);
    List<List<double>> constraints = VennUtil.zerosM(sets.length, sets.length);

    for (final current in dataList.where((x) => x.sets.length == 2)) {
      int left = setIds[current.sets[0]]!;
      int right = setIds[current.sets[1]]!;

      double r1 = sqrt(sets[left].size / pi);
      double r2 = sqrt(sets[right].size / pi);
      double distance = _distanceFromIntersectArea(r1, r2, current.size);

      distances[left][right] = distances[right][left] = distance;
      double c = 0;
      if (current.size + _kSmall >= min(sets[left].size, sets[right].size)) {
        c = 1;
      } else if (current.size <= _kSmall) {
        c = -1;
      }
      constraints[left][right] = constraints[right][left] = c;
    }

    return (distances, constraints);
  }

  double _constrainedMDSGradient(
    List<double> x,
    List<double> fxPrime,
    List<List<double>> distances,
    List<List<double>> constraints,
  ) {
    double loss = 0;
    fxPrime.fillRange(0, fxPrime.length, 0);
    for (int i = 0; i < distances.length; ++i) {
      var xi = x[2 * i], yi = x[2 * i + 1];
      for (var j = i + 1; j < distances.length; ++j) {
        var xj = x[2 * j],
            yj = x[2 * j + 1],
            dij = distances[i][j],
            constraint = constraints[i][j];

        var squaredDistance = (xj - xi) * (xj - xi) + (yj - yi) * (yj - yi),
            distance = sqrt(squaredDistance),
            delta = squaredDistance - dij * dij;

        if (((constraint > 0) && (distance <= dij)) ||
            ((constraint < 0) && (distance >= dij))) {
          continue;
        }

        loss += delta * delta;

        fxPrime[2 * i] += 4 * delta * (xi - xj);
        fxPrime[2 * i + 1] += 4 * delta * (yi - yj);

        fxPrime[2 * j] += 4 * delta * (xj - xi);
        fxPrime[2 * j + 1] += 4 * delta * (yj - yi);
      }
    }

    return loss;
  }

  Map<String, VennCircle> _bestInitialLayout(List<VennData> dataList) {
    Map<String, VennCircle> initial = _greedyLayout(dataList);
    final loss = config.lossFunction ?? _lossFunction;
    if (dataList.length >= 8) {
      Map<String, VennCircle> constrained = _constrainedMDSLayout(dataList);
      var constrainedLoss = loss(constrained, dataList);
      var greedyLoss = loss(initial, dataList);
      if (constrainedLoss + 1e-8 < greedyLoss) {
        initial = constrained;
      }
    }
    return initial;
  }

  Map<String, VennCircle> _constrainedMDSLayout(List<VennData> dataList) {
    final int restarts = config.restarts;
    List<VennData> sets = [];
    Map<String, int> setIds = {};
    for (int i = 0; i < dataList.length; ++i) {
      var area = dataList[i];
      if (area.sets.length == 1) {
        setIds[area.sets[0]] = sets.length;
        sets.add(area);
      }
    }
    final (dis, cons) = _getDistanceMatrices(dataList, sets, setIds);
    List<List<double>> distances = dis;
    List<List<double>> constraints = cons;

    double norm =
        VennUtil.norm2(distances.map(VennUtil.norm2).toList()) /
        (distances.length);

    distances = distances
        .map((row) => row.map((v) => v / norm).toList())
        .toList();

    obj(List<double> x, List<double> fxPrime) {
      return _constrainedMDSGradient(x, fxPrime, distances, constraints);
    }

    CGResult? best;
    final random = Random();
    for (int i = 0; i < restarts; ++i) {
      List<double> initial = List.generate(
        distances.length * 2,
        (_) => random.nextDouble(),
      );
      final current = CG.conjugateGradient(
        obj,
        initial,
        maxIterations: config.maxIterations,
        history: config.history,
      );
      if (best == null || (current.fx < best.fx)) {
        best = current;
      }
    }
    var positions = best!.x;
    Map<String, Venn> circles = {};
    for (int i = 0; i < sets.length; ++i) {
      var set = sets[i];
      circles[set.sets[0]] = Venn.of(
        x: positions[2 * i] * norm,
        y: positions[2 * i + 1] * norm,
        radius: sqrt(set.size / pi),
      );
    }

    if (config.history != null) {
      for (var c in config.history!) {
        var list = c["x"];
        if (list is List<num>) {
          c['x'] = VennUtil.scale2(list, norm);
        }
      }
    }
    return circles;
  }

  Map<String, VennCircle> _greedyLayout(List<VennData> dataList) {
    var loss = config.lossFunction ?? _lossFunction;
    Map<String, Venn> circles = {};
    Map<String, List<VennOverlap>> setOverlaps = {};

    for (var i = 0; i < dataList.length; ++i) {
      var area = dataList[i];
      if (area.sets.length == 1) {
        String set = area.sets[0];
        circles[set] = Venn.of(
          x: 1e10,
          y: 1e10,
          rowId: circles.length,
          size: area.size,
          radius: sqrt(area.size / pi),
        );
        setOverlaps[set] = [];
      }
    }
    dataList = dataList.where((a) => a.sets.length == 2).toList();

    for (int i = 0; i < dataList.length; ++i) {
      final current = dataList[i];
      double weight = current.weight ?? 1.0;
      var left = current.sets[0], right = current.sets[1];

      if (current.size + _kSmall >=
          min(circles[left]!.size, circles[right]!.size)) {
        weight = 0;
      }

      setOverlaps[left]!.add(
        VennOverlap(set: right, size: current.size, weight: weight),
      );
      setOverlaps[right]!.add(
        VennOverlap(set: left, size: current.size, weight: weight),
      );
    }
    List<VennOverlap> mostOverlapped = [];
    for (var set in setOverlaps.keys) {
      double size = 0;
      for (final v in setOverlaps[set]!) {
        size += v.size * v.weight;
      }
      mostOverlapped.add(VennOverlap(set: set, size: size));
    }
    mostOverlapped.sort((a, b) => b.size.compareTo(a.size));

    Map<String, bool> positioned = {};

    positionSet(VennPoint point, String index) {
      circles[index]!.x = point.x;
      circles[index]!.y = point.y;
      positioned[index] = true;
    }

    positionSet(VennPoint(0, 0), mostOverlapped[0].set);

    isPositioned(VennOverlap element) {
      return positioned[element.set] != null;
    }

    sortOrder(VennOverlap a, VennOverlap b) => b.size.compareTo(a.size);

    for (int i = 1; i < mostOverlapped.length; ++i) {
      var setIndex = mostOverlapped[i].set;

      var overlap = setOverlaps[setIndex]!.where(isPositioned).toList();

      var set = circles[setIndex]!;
      overlap.sort(sortOrder);

      if (overlap.isEmpty) {
        // 该集合与其他已放置的集合没有任何重叠，将其放在远离已有集合的位置
        double maxX = 0, maxY = 0;
        for (var c in circles.values) {
          maxX = max(maxX, c.x.abs() + c.radius);
          maxY = max(maxY, c.y.abs() + c.radius);
        }
        positionSet(
          VennPoint(maxX + set.radius + 10, maxY + set.radius + 10),
          setIndex,
        );
        continue;
      }

      List<VennPoint> points = [];
      for (var j = 0; j < overlap.length; ++j) {
        var p1 = circles[overlap[j].set]!,
            d1 = _distanceFromIntersectArea(
              set.radius,
              p1.radius,
              overlap[j].size,
            );
        points.add(VennPoint(p1.x + d1, p1.y));
        points.add(VennPoint(p1.x - d1, p1.y));
        points.add(VennPoint(p1.x, p1.y + d1));
        points.add(VennPoint(p1.x, p1.y - d1));

        for (var k = j + 1; k < overlap.length; ++k) {
          var p2 = circles[overlap[k].set]!,
              d2 = _distanceFromIntersectArea(
                set.radius,
                p2.radius,
                overlap[k].size,
              );
          List<VennPoint> extraPoints = VennUtil.circleCircleIntersection(
            VennCircle.of(x: p1.x, y: p1.y, radius: d1),
            VennCircle.of(x: p2.x, y: p2.y, radius: d2),
          );
          points.addAll(extraPoints);
        }
      }

      double bestLoss = 1e50;
      VennPoint bestPoint = points[0];
      for (var p in points) {
        circles[setIndex]!.x = p.x;
        circles[setIndex]!.y = p.y;
        var localLoss = loss(circles, dataList);
        if (localLoss < bestLoss) {
          bestLoss = localLoss;
          bestPoint = p;
        }
      }
      positionSet(bestPoint, setIndex);
    }
    return circles;
  }

  double _lossFunction(Map<String, VennCircle> sets, List<VennData> overlaps) {
    double output = 0;
    List<VennCircle> getCircles(List<String> indices) {
      return indices.map((i) => sets[i]!).toList();
    }

    for (var i = 0; i < overlaps.length; ++i) {
      var area = overlaps[i];
      double overlap = 0;
      if (area.sets.length == 1) {
        continue;
      }
      if (area.sets.length == 2) {
        var left = sets[area.sets[0]]!, right = sets[area.sets[1]]!;
        overlap = VennUtil.circleOverlap(
          left.radius,
          right.radius,
          VennUtil.distance(left, right),
        );
      } else {
        overlap = VennUtil.intersectionArea(getCircles(area.sets), null);
      }
      var weight = area.weight ?? 1.0;
      output += weight * (overlap - area.size) * (overlap - area.size);
    }
    return output;
  }

  static void _orientateCircles(
    List<VennCircle> circles,
    double orientation,
    Comparator<VennCircle>? orientationOrder,
  ) {
    if (orientationOrder == null) {
      circles.sort((a, b) => b.radius.compareTo(a.radius));
    } else {
      circles.sort(orientationOrder);
    }

    if (circles.isNotEmpty) {
      var largestX = circles[0].x, largestY = circles[0].y;
      for (int i = 0; i < circles.length; ++i) {
        circles[i].x -= largestX;
        circles[i].y -= largestY;
      }
    }

    if (circles.length == 2) {
      var dist = VennUtil.distance(circles[0], circles[1]);
      if (dist < (circles[1].radius - circles[0].radius).abs()) {
        circles[1].x =
            circles[0].x + circles[0].radius - circles[1].radius - _kSmall;
        circles[1].y = circles[0].y;
      }
    }

    if (circles.length > 1) {
      var rotation = atan2(circles[1].x, circles[1].y) - orientation,
          c = cos(rotation),
          s = sin(rotation);

      for (int i = 0; i < circles.length; ++i) {
        double x = circles[i].x;
        double y = circles[i].y;
        circles[i].x = c * x - s * y;
        circles[i].y = s * x + c * y;
      }
    }

    if (circles.length > 2) {
      var angle = atan2(circles[2].x, circles[2].y) - orientation;
      while (angle < 0) {
        angle += 2 * pi;
      }
      while (angle > 2 * pi) {
        angle -= 2 * pi;
      }
      if (angle > pi) {
        var slope = circles[1].y / (_kSmall + circles[1].x);
        for (int i = 0; i < circles.length; ++i) {
          var d = (circles[i].x + slope * circles[i].y) / (1 + slope * slope);
          circles[i].x = 2 * d - circles[i].x;
          circles[i].y = 2 * d * slope - circles[i].y;
        }
      }
    }
  }

  static List<VennCircleList> _disjointCluster(List<VennCircle> circles) {
    for (var c in circles) {
      c.parent = c;
    }
    VennCircle find(VennCircle circle) {
      if (circle.parent != circle) {
        circle.parent = find(circle.parent!);
      }
      return circle.parent!;
    }

    union(VennCircle x, VennCircle y) {
      var xRoot = find(x), yRoot = find(y);
      xRoot.parent = yRoot;
    }

    for (var i = 0; i < circles.length; ++i) {
      for (var j = i + 1; j < circles.length; ++j) {
        var maxDistance = circles[i].radius + circles[j].radius;
        if (VennUtil.distance(circles[i], circles[j]) + _kSmall < maxDistance) {
          union(circles[j], circles[i]);
        }
      }
    }
    Map<String, VennCircleList> disjointClusters = {};
    for (int i = 0; i < circles.length; ++i) {
      String setid = find(circles[i]).parent!.setId!;
      if (!disjointClusters.containsKey(setid)) {
        disjointClusters[setid] = VennCircleList();
      }
      disjointClusters[setid]!.add(circles[i]);
    }
    for (var c in circles) {
      c.parent = null;
    }
    return disjointClusters.values.toList();
  }

  static Rect _boundingBox(List<VennCircle> circles) {
    double top = double.maxFinite;
    double left = double.maxFinite;
    double right = -double.maxFinite;
    double bottom = -double.maxFinite;

    for (var c in circles) {
      left = min(left, c.x - c.radius);
      top = min(top, c.y - c.radius);
      right = max(right, c.x + c.radius);
      bottom = max(bottom, c.y + c.radius);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static Map<String, VennCircle> _normalizeSolution(
    Map<String, VennCircle> solution,
    double? orientation, [
    Comparator<VennCircle>? orientationOrder,
  ]) {
    orientation ??= pi / 2;

    VennCircleList circles = VennCircleList();
    for (var entry in solution.entries) {
      var previous = entry.value;
      circles.add(
        VennCircle.of(x: previous.x, y: previous.y, radius: previous.radius)
          ..setId = entry.key,
      );
    }
    List<VennCircleList> clusters = _disjointCluster(circles.list);
    for (final c in clusters) {
      _orientateCircles(c.list, orientation, orientationOrder);

      final bounds = _boundingBox(c.list);
      c.size = bounds.width * bounds.height;
      c.bounds = bounds;
    }
    clusters.sort((a, b) => b.size.compareTo(a.size));
    circles = clusters[0];
    Rect returnBounds = circles.bounds;
    final spacing = returnBounds.width / 50;
    addCluster(VennCircleList? cluster, right, bottom) {
      if (cluster == null) return;

      var bounds = cluster.bounds;
      double xOffset;
      double yOffset;
      double centreing;
      if (right) {
        xOffset = returnBounds.right - bounds.left + spacing;
      } else {
        xOffset = returnBounds.right - bounds.right;
        centreing = bounds.width / 2 - returnBounds.width / 2;
        if (centreing < 0) xOffset += centreing;
      }

      if (bottom) {
        yOffset = returnBounds.bottom - bounds.top + spacing;
      } else {
        yOffset = returnBounds.bottom - bounds.bottom;
        centreing = bounds.height / 2 - returnBounds.height / 2;
        if (centreing < 0) yOffset += centreing;
      }

      for (var j = 0; j < cluster.list.length; ++j) {
        cluster.list[j].x += xOffset;
        cluster.list[j].y += yOffset;
        circles.add(cluster.list[j]);
      }
    }

    var index = 1;
    while (index < clusters.length) {
      addCluster(clusters.safeGet(index), true, false);
      addCluster(clusters.safeGet(index + 1), false, true);
      addCluster(clusters.safeGet(index + 2), true, true);
      index += 3;

      returnBounds = _boundingBox(circles.list);
    }

    Map<String, VennCircle> ret = {};
    for (final c in circles.list) {
      ret[c.setId!] = c;
    }
    return ret;
  }

  static Map<String, VennCircle> _scaleSolution(
    Map<String, VennCircle> solution,
    double width,
    double height,
    double padding,
    bool scaleToFit,
  ) {
    List<VennCircle> circles = [];
    List<String> setIds = [];

    for (var entry in solution.entries) {
      setIds.add(entry.key);
      circles.add(entry.value);
    }

    width -= 2 * padding;
    height -= 2 * padding;

    Rect bounds = _boundingBox(circles);
    if (bounds.width == 0 || bounds.height == 0) {
      debugPrint("not scaling solution: zero size detected\nBox:$bounds");
      return solution;
    }
    double xScaling, yScaling;
    // 当 scaleToFit 为 true 时，根据实际边界缩放以适应画布
    // 当 scaleToFit 为 false 时，使用当前 VM 单位的绝对尺寸（仅居中放置）
    if (scaleToFit) {
      xScaling = width / bounds.width;
      yScaling = height / bounds.height;
    } else {
      // 保持当前 VM 坐标系的绝对尺寸，不进行缩放
      xScaling = 1.0;
      yScaling = 1.0;
    }

    double scaling = min(yScaling, xScaling),
        xOffset = (width - bounds.width * scaling) / 2,
        yOffset = (height - bounds.height * scaling) / 2;

    Map<String, VennCircle> scaled = {};
    for (var i = 0; i < circles.length; ++i) {
      var circle = circles[i];
      scaled[setIds[i]] = VennCircle.of(
        radius: scaling * circle.radius,
        x: padding + xOffset + (circle.x - bounds.left) * scaling,
        y: padding + yOffset + (circle.y - bounds.top) * scaling,
      );
    }
    return scaled;
  }

  static Map<List<String>, VennPoint> computeTextCentres(
    Map<String, VennCircle> circles,
    List<VennData> areas,
    bool symmetricalTextCentre,
  ) {
    final Map<List<String>, VennPoint> ret = {};
    final overlapped = _getOverlappingCircles(circles);
    for (int i = 0; i < areas.length; ++i) {
      final area = areas[i].sets;
      final areaIds = {};
      final exclude = {};

      for (int j = 0; j < area.length; ++j) {
        areaIds[area[j]] = true;
        final overlaps = overlapped[area[j]]!;
        for (int k = 0; k < overlaps.length; ++k) {
          exclude[overlaps[k]] = true;
        }
      }

      final List<VennCircle> interior = [];
      final List<VennCircle> exterior = [];

      for (var setId in circles.keys) {
        if (areaIds.containsKey(setId)) {
          interior.add(circles[setId]!);
        } else if (!exclude.containsKey(setId)) {
          exterior.add(circles[setId]!);
        }
      }
      ret[area] = _computeTextCentre(interior, exterior, symmetricalTextCentre);
    }
    return ret;
  }

  static VennPoint _computeTextCentre(
    List<VennCircle> interior,
    List<VennCircle> exterior,
    bool symmetricalTextCentre,
  ) {
    if (interior.isEmpty) {
      return VennPoint(0, -1000)..disjoint = true;
    }

    List<VennPoint> points = [];

    for (var c in interior) {
      points.add(VennPoint(c.x, c.y));
      points.add(VennPoint(c.x + c.radius / 2, c.y));
      points.add(VennPoint(c.x - c.radius / 2, c.y));
      points.add(VennPoint(c.x, c.y + c.radius / 2));
      points.add(VennPoint(c.x, c.y - c.radius / 2));
    }

    var initial = points[0];
    var margin = _circleMargin(points[0], interior, exterior);

    for (int i = 1; i < points.length; ++i) {
      final m = _circleMargin(points[i], interior, exterior);
      if (m >= margin) {
        initial = points[i];
        margin = m;
      }
    }

    final solution = NelderMead.nelderMead(
      (p) => -1 * _circleMargin(VennPoint(p[0], p[1]), interior, exterior),
      [initial.x, initial.y],
      VennConfig(maxIterations: 500, minErrorDelta: _kSmall),
    ).x;

    final VennPoint ret = VennPoint(
      symmetricalTextCentre ? 0 : solution[0],
      solution[1],
    );

    bool valid = true;
    for (var i in interior) {
      if (VennUtil.distance(ret, i) > i.radius) {
        valid = false;
        break;
      }
    }

    for (var e in exterior) {
      if (VennUtil.distance(ret, e) < e.radius) {
        valid = false;
        break;
      }
    }
    if (valid) {
      return ret;
    }

    if (interior.length == 1) {
      return VennPoint(interior[0].x, interior[0].y);
    }
    VennStats areaStats = VennStats();
    VennUtil.intersectionArea(interior, areaStats);

    if (areaStats.arcs.isEmpty) {
      return VennPoint(0, -1000)..disjoint = true;
    }
    if (areaStats.arcs.length == 1) {
      return VennPoint(areaStats.arcs[0].circle.x, areaStats.arcs[0].circle.y);
    }
    if (exterior.isNotEmpty) {
      return _computeTextCentre(interior, [], false);
    }

    return VennUtil.getCenter(areaStats.arcs.map((a) => a.p1).toList());
  }

  static double _circleMargin(
    VennPoint current,
    List<VennCircle> interior,
    List<VennCircle> exterior,
  ) {
    double margin =
        interior[0].radius - VennUtil.distance(interior[0], current);

    for (int i = 1; i < interior.length; ++i) {
      final m = interior[i].radius - VennUtil.distance(interior[i], current);
      if (m <= margin) {
        margin = m;
      }
    }

    for (int i = 0; i < exterior.length; ++i) {
      double m = VennUtil.distance(exterior[i], current) - exterior[i].radius;
      if (m <= margin) {
        margin = m;
      }
    }
    return margin;
  }

  static List<VennArc> _intersectionAreaArcs(List<VennCircle> circles) {
    if (circles.isEmpty) {
      return [];
    }
    final stats = VennStats();
    VennUtil.intersectionArea(circles, stats);
    return stats.arcs;
  }

  static Map<String, List<String>> _getOverlappingCircles(
    Map<String, VennCircle> circles,
  ) {
    final Map<String, List<String>> ret = {};
    List<String> circleIds = circles.keys.toList();
    for (var c in circleIds) {
      ret[c] = [];
    }
    for (int i = 0; i < circleIds.length; i++) {
      final ci = circleIds[i];
      final a = circles[ci]!;
      for (int j = i + 1; j < circleIds.length; ++j) {
        final cj = circleIds[j];
        final b = circles[cj]!;
        final d = VennUtil.distance(a, b);
        if (d + b.radius <= a.radius + _kSmall) {
          ret[cj]!.add(ci);
        } else if (d + a.radius <= b.radius + _kSmall) {
          ret[ci]!.add(cj);
        }
      }
    }
    return ret;
  }

  /// 给定一组集合，计算并返回所有非空的两两交集（已去重）
  ///
  /// 例如：groups = `[{A,B}, {B,C}, {A,C}]` 返回 {{A,B}, {B,C}, {A,C}}
  /// 重复的交集（如 {A,B} 和 {B,A}）会被自动去重。
  ///
  /// 时间复杂度 O(N²·M)，其中 N 是 groups 的数量，M 是平均集合大小。
  static Set<List<String>> computeAllIntersectSets(List<Set<String>> groups) {
    List<String> intersectSet(Set<String> s1, Set<String> s2) {
      final maxSet = s1.length > s2.length ? s1 : s2;
      final minSet = s1.length <= s2.length ? s1 : s2;
      final resultSet = <String>{};
      for (var s in minSet) {
        if (maxSet.contains(s)) {
          resultSet.add(s);
        }
      }
      var list = resultSet.toList();
      list.sort();
      return list;
    }

    Map<String, List<String>> setMap = {};
    final N = groups.length;
    for (int i = 0; i < N; i++) {
      final preSet = groups[i];
      for (int j = i + 1; j < N; j++) {
        final curSet = groups[j];
        final interList = intersectSet(preSet, curSet);
        if (interList.isEmpty) {
          continue;
        }
        final key = interList.join("|");
        setMap[key] = interList;
      }
    }
    return setMap.values.toSet();
  }
}

final class VennData {
  final List<String> sets;
  final double size;
  final double? weight;

  const VennData({required this.sets, required this.size, this.weight});
}

final class Venn extends VennCircle {
  final int rowId;
  final double size;

  static Venn of({
    required double x,
    required double y,
    required double radius,
    int rowId = 0,
    double size = 0,
  }) {
    return Venn(x, y, radius, rowId, size);
  }

  Venn(super.x, super.y, super.radius, this.rowId, this.size);
}

final class VennResult {
  final VennData data;
  final VennPoint textCenter;
  final List<VennArc> arcs;
  final List<VennCircle> circles;

  VennResult({
    required this.data,
    required this.arcs,
    required this.textCenter,
    required this.circles,
  });

  /// 区域在布局像素坐标中的包围盒
  Rect get bounds => toPath().getBounds();

  /// 将交集边界转换为闭合路径，空交集返回空路径
  Path toPath() {
    final path = Path();
    if (arcs.isEmpty) {
      return path;
    }
    if (arcs.length == 1) {
      // 单圆或完全包含时，边界是一整个圆
      final circle = arcs.single.circle;
      if (circle.radius > 0) {
        path.addOval(
          Rect.fromCircle(
            center: Offset(circle.x, circle.y),
            radius: circle.radius,
          ),
        );
      }
      return path;
    }

    path.moveTo(arcs.first.p2.x, arcs.first.p2.y);
    for (final arc in arcs) {
      // 边界按 p2 到 p1 顺时针连接，弓高超过半径时使用大弧
      path.arcToPoint(
        Offset(arc.p1.x, arc.p1.y),
        radius: Radius.circular(arc.circle.radius),
        largeArc: arc.width > arc.circle.radius,
        clockwise: true,
      );
    }
    return path..close();
  }
}
