import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align, Element;
import 'package:graviz/graviz.dart';

import '../../../data/penguins_data.dart' show penguinsCsv;
import '../../../model/base.dart';

import '../../source_code.g.dart';

const _variables = <String>[
  'culmen_length_mm',
  'culmen_depth_mm',
  'flipper_length_mm',
  'body_mass_g',
];

const _speciesColors = <String, Color>{
  'Adelie': Color(0xff1f77b4),
  'Gentoo': Color(0xffff7f0e),
  'Chinstrap': Color(0xff2ca02c),
};

const _pointColorOpacity = 0.7;
const _pointSize = 7.0;

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/brushable-scatterplot-matrix
final pointMatrixExample = ExampleItem.of(
  '可刷选散点矩阵图',
  'assets/previews/charts/point/point_matrix.png',
  sourceCode: exampleSources['charts/point/point_matrix.dart']!,
  builder: (_) => const _ScatterplotMatrix(),
);

class _ScatterplotMatrix extends StatefulWidget {
  const _ScatterplotMatrix();

  @override
  State<_ScatterplotMatrix> createState() => _ScatterplotMatrixState();
}

class _ScatterplotMatrixState extends State<_ScatterplotMatrix> {
  final _data = CSVDataProvider(
    penguinsCsv,
    transform: [
      CustomTransform((rows) {
        final indexed = [
          for (final (index, row) in rows.indexed) {...row, 'sourceIndex': index},
        ];
        // 图例按类别首次出现的顺序生成。
        return [
          for (final species in _speciesColors.keys)
            ...indexed.where((row) => row['species'] == species),
        ];
      }),
    ],
  );

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, math.max(0.0, constraints.maxHeight - 32));
        return Chart(_buildOption(_data, side));
      },
    ),
  );
}

ChartOption _buildOption(DataProvider<Map<String, Object?>> data, double side) {
  final panel = _MatrixCoord();
  final fields = [for (final field in _variables) CompositionField(field)];
  final points = PointMark<Map<String, Object?>>(
    coordId: panel.id,
    dataProvider: data,
    animation: AnimationSpec.none,
    layoutTransform: const _PointOrder(),
    stateResolver: _resolveBrushState,
    encoders: [
      xField(_variables.first),
      yField(_variables.first),
      styleField(
        'species',
        scale: ScaleSpec(
          type: ScaleType.ordinal,
          domains: _speciesColors.keys.toList(),
          ranges: [
            for (final color in _speciesColors.values)
              PaintStyle.fill(fillColor: color.withValues(alpha: _pointColorOpacity)),
          ],
        ),
      ),
      Encoder.valueOf(dim: Dim.width, value: _pointSize),
      Encoder.valueOf(dim: Dim.height, value: _pointSize),
    ],
  );

  return ChartOption(
    padding: EdgeInsets.zero,
    coord: [panel],
    marks: [points],
    composition: SpaceLayer(
      children: [
        LayerItem(
          align: Gravity.center,
          width: SizeParams.exactly(side),
          height: SizeParams.exactly(side),
          child: RepeatMatrix(xFields: fields, yFields: fields, marks: [points], gap: 0),
        ),
      ],
    ),
    legend: const Legend(
      align: Align.center,
      icon: ShapeSpec.circle,
      hGap: 16,
      padding: EdgeInsets.symmetric(vertical: 8),
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size.square(8), itemGap: 4),
    ),
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(fontSize: 11, color: Color(0xff555555)),
      ),
    ),
    toolTip: null,
    interactions: [_MatrixBrushInteraction(brush: _matrixBrush)],
  );
}

class _PointOrder extends PointLayout {
  const _PointOrder();

  @override
  void sortElements(MarkView view, List<MarkElement> elements) {
    // 重叠的散点仍按 CSV 中的顺序绘制。
    int sourceIndex(MarkElement element) =>
        ((element as LeafElement).datum.origin as Map<String, Object?>)['sourceIndex'] as int;
    elements.sort((a, b) => sourceIndex(a).compareTo(sourceIndex(b)));
  }
}

class _MatrixCoord extends Cartesian {
  _MatrixCoord({super.id}) : super(padding: const EdgeInsets.all(2));

  @override
  Coord copyWith({required String id}) => _MatrixCoord(id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final x = mark.encoders.firstWhere((encoder) => encoder.dim == Dim.x).fieldName;
    final y = mark.encoders.firstWhere((encoder) => encoder.dim == Dim.y).fieldName;
    final panel = Cartesian(
      id: id,
      padding: padding,
      axisStyles: _axisStyles(
        showXLabels: y == _variables.last,
        showYLabels: x == _variables.first,
      ),
    );
    return _MatrixCellView(context, panel, x == y ? x : null);
  }
}

class _MatrixCellView extends GridCoordView {
  final String? caption;

  _MatrixCellView(super.context, super.coord, this.caption);

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    final text = caption;
    if (text == null) return;
    final label = Text2(
      text: text,
      align: Alignment.topLeft,
      alignPoint: windowBox.topLeft + Offset(windowBox.width * .05, windowBox.height * .06),
      labelStyle: const LabelStyle(
        textStyle: TextStyle(
          color: Color(0xff333333),
          fontSize: 8,
          fontWeight: FontWeight.w700,
          fontFamily: 'NotoSansSC',
        ),
        maxLines: 1,
        maxWidth: 100,
        direction: AxisDir.horizontal,
      ),
    );
    label.draw(canvas, null);
    label.dispose();
  }
}

List<AxisSpec> _axisStyles({required bool showXLabels, required bool showYLabels}) {
  const hidden = Color(0x00000000);
  const splitLineStyle = PaintStyle.stroke(strokeColor: Color(0xffe3e3e3), strokeWidth: 1);
  const frameLine = AxisLine(width: 1, style: PaintStyle.stroke(strokeColor: Color(0xffbbbbbb)));
  return [
    AxisSpec.ofX(
      title: null,
      line: frameLine,
      tick: null,
      label: AxisLabel(
        interval: 0,
        hideOverLap: true,
        padding: 2,
        labelExtendSize: 12,
        style: LabelStyle(
          textStyle: TextStyle(
            color: showXLabels ? const Color(0xff555555) : hidden,
            fontSize: 7,
            fontFamily: 'NotoSansSC',
          ),
        ),
      ),
      splitLine: const SplitLine(s1: splitLineStyle, s2: splitLineStyle),
    ),
    AxisSpec.ofY(
      title: null,
      line: frameLine,
      tick: null,
      label: AxisLabel(
        interval: 0,
        hideOverLap: true,
        padding: 2,
        labelExtendSize: 22,
        style: LabelStyle(
          textStyle: TextStyle(
            color: showYLabels ? const Color(0xff555555) : hidden,
            fontSize: 7,
            fontFamily: 'NotoSansSC',
          ),
        ),
      ),
      splitLine: const SplitLine(s1: splitLineStyle, s2: splitLineStyle),
    ),
  ];
}

final _matrixBrush = Brush(
  style: const PaintStyle(
    fillColor: Color(0x4d777777),
    strokeColor: Color(0xccffffff),
    strokeWidth: 1,
  ),
  handleRadius: 4,
  maskPainter: (canvas, bounds, selectionRect, brush) {
    canvas.drawRect(selectionRect, const PaintStyle(fillColor: Color(0x4d777777)).asPaint(false));
    canvas.drawRect(
      selectionRect,
      const PaintStyle.stroke(strokeColor: Color(0xd9ffffff)).asPaint(true),
    );
  },
  handlesPainter: (canvas, selectionRect, brush) {
    final paint = const PaintStyle(fillColor: Color(0x80777777)).asPaint(false);
    for (final point in [
      selectionRect.topLeft,
      selectionRect.topRight,
      selectionRect.bottomLeft,
      selectionRect.bottomRight,
    ]) {
      canvas.drawRect(Rect.fromCenter(center: point, width: 6, height: 6), paint);
    }
  },
);

StyleFilter? _resolveBrushState(Set<NodeState>? states) {
  if (states == null || states.contains(NodeState.active)) {
    return null;
  }
  if (states.contains(NodeState.inactive)) {
    return const TintFilter(Color(0x2480929f));
  }
  return null;
}

/// 在任意单元格刷选时，按同一批数据行联动高亮整个矩阵。
class _MatrixBrushInteraction extends AbstractBrushInteraction {
  _MatrixBrushInteraction({required super.brush});

  CoordView? _activeCoord;

  @override
  void didStartBrush(Context c, CoordView coord, Rect? rect) {
    final previous = _activeCoord;
    if (previous != null && !identical(previous, coord)) {
      dispatchAction(
        BrushAction(
          op: BrushOp.clear,
          globalRect: Rect.zero,
          coord: previous,
          brush: brush,
          notifyEvent: false,
        ),
      );
    }
    _activeCoord = coord;
    if (rect != null) {
      _applySelection(c, coord, rect);
    }
  }

  @override
  void didUpdateBrush(Context c, CoordView coord, Rect rect) => _applySelection(c, coord, rect);

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) => _applySelection(c, coord, rect);

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) => _applySelection(c, coord, rect);

  @override
  void didCancelBrush(Context c, CoordView coord) {
    _clearSelection(c);
    _activeCoord = null;
  }

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    if (c != null) {
      _clearSelection(c);
    }
    _activeCoord = null;
  }

  @override
  void willDisposeBrush(CoordView? coord) {
    _activeCoord = null;
  }

  void _applySelection(Context c, CoordView coord, Rect globalRect) {
    if (globalRect.width <= 0 || globalRect.height <= 0) {
      return;
    }

    final selectedRows = <int>{};
    for (final view in markViewsOfCoord(coord)) {
      if (view.mark is! PointMark) {
        continue;
      }
      final localRect = InteractionUtil.globalRectToLocal(view, globalRect);
      for (final element in view.getAllElements()) {
        if (element is! LeafElement) {
          continue;
        }
        final boundary = element.boundary.asRect;
        if (boundary.isEmpty || !localRect.contains(boundary.center)) {
          continue;
        }
        selectedRows.add(element.datum.rowData.index);
      }
    }

    final dirty = <MarkView, List<Rect>>{};
    for (final view in c.viewManager.markViewMap.values) {
      if (view.mark is! PointMark || !view.isInteractive || !view.hasSize) {
        continue;
      }
      for (final element in view.getAllElements()) {
        if (element is! LeafElement) {
          continue;
        }
        final selected = selectedRows.contains(element.datum.rowData.index);
        _applyState(
          dirty,
          view,
          element,
          selected ? stateApplier.setActive : stateApplier.setInactive,
        );
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  void _clearSelection(Context c) {
    final dirty = <MarkView, List<Rect>>{};
    for (final view in c.viewManager.markViewMap.values) {
      if (view.mark is! PointMark || !view.isInteractive || !view.hasSize) {
        continue;
      }
      for (final element in view.getAllElements()) {
        _applyState(dirty, view, element, stateApplier.clear);
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  void _applyState(
    Map<MarkView, List<Rect>> dirty,
    MarkView view,
    Element element,
    bool Function(Element) apply,
  ) {
    final rect = stateApplier.applyState(element, apply);
    if (rect != null) {
      dirty.putIfAbsent(view, () => <Rect>[]).add(rect);
    }
  }
}
