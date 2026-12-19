part of '../tree_layouts.dart';

// 改编自 Matteo Abrate 的 Tangled Tree Visualization II
// Copyright 2022 Matteo Abrate - IIT CNR
// MIT 许可见 assets/data/treemap/tree_layouts/LICENSE-Tangled-Tree.txt
class _TangleNode {
  final String id;
  final int level;
  final List<String> parentIds;
  final List<_TangleNode> parents = [];
  final Map<String, List<_TangleBundle>> families = {};
  final Map<String, int> familyIndex = {};
  _TangleBundle? bundle;
  double x = 0, y = 0, height = 0;

  _TangleNode(this.id, this.level, this.parentIds);

  double slot(_TangleBundle bundle) => y + familyIndex[bundle.id]! * 4 - families.length * 2 + 2;
}

class _TangleBundle {
  final String id;
  final int level;
  final int index;
  final List<_TangleNode> parents;
  final List<_TangleLink> links = [];
  double x = 0, y = 0;

  _TangleBundle(this.id, this.level, this.index, this.parents);

  int get span => level - parents.map((parent) => parent.level).reduce(math.min);
}

class _TangleLink {
  final _TangleNode source;
  final _TangleNode target;
  final _TangleBundle bundle;
  late final double initialSourceY = source.y;
  late final double initialTargetY = target.slot(bundle);
  _TangleLink(this.source, this.target, this.bundle);
}

const _bundleColors = [
  Color(0xFF1B9E77),
  Color(0xFFD95F02),
  Color(0xFF7570B3),
  Color(0xFFE7298A),
  Color(0xFF66A61E),
  Color(0xFFE6AB02),
  Color(0xFFA6761D),
  Color(0xFF666666),
];

class _FamilySettings {
  double nodeGap = 22, levelGap = 70, bundleGap = 14, radius = 16;

  List<Widget> controls(void Function(VoidCallback) change) => [
    section('家族连线'),
    slider('圆角半径', radius, (v) => change(() => radius = v), max: 22),
    slider('线束间距', bundleGap, (v) => change(() => bundleGap = v), min: 6, max: 32),
    section('布局'),
    slider('节点间距', nodeGap, (v) => change(() => nodeGap = v), min: 16, max: 52),
    slider('层级间距', levelGap, (v) => change(() => levelGap = v), min: 48, max: 160),
  ];
}

_Diagram _tangledDiagram(List raw, _FamilySettings settings) {
  final _FamilySettings(:nodeGap, :levelGap, :bundleGap, :radius) = settings;
  final levels = [
    for (var i = 0; i < raw.length; i++)
      [
        for (final row in raw[i] as List)
          _TangleNode(row['id'] as String, i, (row['parents'] as List? ?? []).cast<String>()),
      ],
  ];
  final nodes = levels.expand((level) => level).toList();
  final index = {for (final node in nodes) node.id: node};
  for (final node in nodes) {
    node.parents.addAll(node.parentIds.map((id) => index[id]!));
  }
  final levelBundles = <List<_TangleBundle>>[];
  for (var level = 0; level < levels.length; level++) {
    final bundles = <String, _TangleBundle>{};
    for (final node in levels[level]) {
      if (node.parents.isEmpty) continue;
      final ids = node.parentIds.toList()..sort();
      final id = ids.join('-X-');
      final bundle = bundles[id];
      if (bundle == null) {
        node.bundle = bundles[id] = _TangleBundle(id, level, bundles.length, node.parents.toList());
      } else {
        bundle.parents.addAll(node.parents);
        node.bundle = bundle;
      }
    }
    levelBundles.add(bundles.values.toList());
  }
  final bundles = levelBundles.expand((level) => level).toList();
  for (final bundle in bundles) {
    for (final parent in bundle.parents) {
      parent.families.putIfAbsent(bundle.id, () => []).add(bundle);
    }
  }
  for (final node in nodes) {
    final families = node.families.entries.toList()
      ..sort(
        (a, b) => b.value
            .map((bundle) => bundle.span)
            .reduce(math.max)
            .compareTo(a.value.map((bundle) => bundle.span).reduce(math.max)),
      );
    for (var i = 0; i < families.length; i++) {
      node.familyIndex[families[i].key] = i;
    }
    node.height = (math.max(1, families.length) - 1) * 4.0;
    for (final parent in node.parents) {
      node.bundle!.links.add(_TangleLink(node, parent, node.bundle!));
    }
  }
  var xOffset = 8.0, yOffset = 8.0;
  for (var level = 0; level < levels.length; level++) {
    xOffset += levelBundles[level].length * bundleGap;
    yOffset += 16;
    for (final node in levels[level]) {
      node.x = node.level * levelGap + xOffset;
      node.y = nodeGap + yOffset + node.height / 2;
      yOffset += nodeGap + node.height;
    }
  }
  var count = 0;
  for (var level = 0; level < levels.length; level++) {
    for (final bundle in levelBundles[level]) {
      bundle.x =
          bundle.parents.map((node) => node.x).reduce(math.max) +
          levelGap +
          (levelBundles[level].length - 1 - bundle.index) * bundleGap;
      bundle.y = count * nodeGap;
      // 在压缩前固定连线坐标，后续各层使用同一份原始间距计算偏移
      for (final link in bundle.links) {
        link.initialSourceY;
        link.initialTargetY;
      }
    }
    count += levels[level].length;
  }
  var compression = 0.0;
  for (var level = 0; level < levels.length; level++) {
    final links = levelBundles[level].expand((bundle) => bundle.links).toList();
    if (links.isNotEmpty) {
      compression +=
          links.map((link) => link.initialSourceY - link.initialTargetY - 48).reduce(math.min) -
          nodeGap;
    }
    for (final node in levels[level]) {
      node.y -= compression;
    }
  }
  final items = <_FixedItem>[];
  for (var i = 0; i < bundles.length; i++) {
    final bundle = bundles[i];
    final path = Path();
    for (final link in bundle.links) {
      final targetY = link.target.slot(bundle);
      final c1 = link.source.level - link.target.level > 1 && radius > 0
          ? math.max(
              0.0,
              [levelGap + radius, bundle.x - link.target.x, bundle.y - targetY].reduce(math.min) -
                  radius,
            )
          : radius;
      path
        ..moveTo(link.target.x, targetY)
        ..lineTo(bundle.x - c1, targetY)
        ..arcToPoint(Offset(bundle.x, targetY + c1), radius: Radius.circular(c1), clockwise: true)
        ..lineTo(bundle.x, link.source.y - radius)
        ..arcToPoint(
          Offset(bundle.x + radius, link.source.y),
          radius: Radius.circular(radius),
          clockwise: false,
        )
        ..lineTo(link.source.x, link.source.y);
    }
    items.add(_FixedItem(_BundleShape(path, _bundleColors[i % _bundleColors.length])));
  }
  for (final node in nodes) {
    items.add(
      _FixedItem(_LabeledNodeShape(Offset(node.x, node.y), node.id, barHeight: node.height)),
    );
  }
  final size = Size(
    nodes.map((node) => node.x).reduce(math.max) + 86,
    nodes.map((node) => node.y).reduce(math.max) + 27,
  );
  return (
    size: size,
    nodes: nodes.length,
    links: bundles.fold(0, (sum, bundle) => sum + bundle.links.length),
    option: _chartOption(
      PointMark<_FixedItem>(
        dataProvider: ConstDataProvider(items),
        encoders: const [],
        layoutTransform: const _FixedLayout(),
        animation: AnimationSpec.none,
      ),
    ),
  );
}

class _BundleShape extends Shape with ShapeMixin {
  final Path path;
  final Color color;
  _BundleShape(this.path, this.color);

  @override
  Path getPath() => path;
  @override
  Boundary onBoundary() => RectBoundary.fromRect(path.getBounds().inflate(3));
  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;
  @override
  List<Curve> onBuildSegments() => const [];
  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 5;
    canvas.drawPath(path, paint);
    canvas.drawPath(
      path,
      paint
        ..color = color
        ..strokeWidth = 2,
    );
  }
}
