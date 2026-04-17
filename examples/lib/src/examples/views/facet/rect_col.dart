import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectColExample = ExampleItem.of(
  '列矩形分面',
  'assets/previews/views/facet/rect_col.png',
  sourceCode: exampleSources['views/facet/rect_col.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 682 / 797,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_options(bounds.maxWidth / 682))),
    ),
  ),
);

const _sites = ['Waseca', 'Crookston', 'Morris', 'University Farm', 'Duluth', 'Grand Rapids'];
// 与分面一样，品种按产量中位数降序排列。
const _varieties = [
  'Trebi',
  'Wisconsin No. 38',
  'No. 457',
  'Glabron',
  'Peatland',
  'Velvet',
  'No. 475',
  'Manchuria',
  'No. 462',
  'Svansota',
];

ChartOption _options(double unit) {
  final data = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/barley.json'),
        ).onBuildDataTable(),
      ),
      SortTransform<Map<String, Object?>>(
        (a, b) =>
            _sites.indexOf(a['site'].toString()).compareTo(_sites.indexOf(b['site'].toString())),
      ),
      MapTransform((row) => {...row, 'year': row['year'].toString()}),
    ],
  );
  final panel = _SitePanel(unit);
  return ChartOption(
    padding: EdgeInsets.fromLTRB(171 * unit, 36 * unit, 173 * unit, 75 * unit),
    animation: AnimationSpec.none,
    legend: Legend(
      maxWidth: null,
      icon: ShapeSpec.rect,
      itemBuilder: const DefaultLegendItemBuilder(iconSize: Size.square(8), itemGap: 4),
      offset: Offset(-137 * unit, -14 * unit),
      margin: EdgeInsets.only(bottom: 6 * unit),
    ),
    coord: [panel],
    composition: FacetRect(
      fieldY: const CompositionField('site'),
      coord: [panel.id],
      gap: 10 * unit,
    ),
    marks: [
      PointMark<Map<String, Object?>>(
        coordId: panel.id,
        dataProvider: data,
        expectedStyleType: StyleType.side,
        encoders: [
          xField(
            'yield',
            scale: const ScaleSpec(
              domains: [12, 68],
              splitCount: 5,
              interval: 10,
              start0: false,
              nice: false,
            ),
          ),
          yField('variety', scale: const ScaleSpec(domains: _varieties)),
          styleField(
            'year',
            scale: const ScaleSpec(
              domains: ['1931', '1932'],
              ranges: [Color(0xff3689ff), Color(0xff45cccc)],
            ),
          ),
          Encoder.valueOf(dim: Dim.width, value: 4.5),
          Encoder.valueOf(dim: Dim.height, value: 4.5),
        ],
      ),
    ],
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(shared: false, clickLock: true),
    ],
  );
}

class _SitePanel extends Cartesian {
  _SitePanel(this.unit, {super.id});

  final double unit;

  @override
  Coord copyWith({required String id}) => _SitePanel(unit, id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final site = (mark.dataProvider.value.first as Map)['site'] as String;
    final isLast = site == _sites.last;
    return _SiteView(
      context,
      Cartesian(
        id: id,

        axisStyles: [
          AxisSpec.ofX(
            title: isLast ? const AxisTitle('yield', align: Align.center, nameGap: 4) : null,
            label: isLast ? _labels : null,
            tick: null,
            splitLine: const SplitLine(dash: [2, 3]),
          ),
          AxisSpec.ofY(
            tick: null,
            label: const AxisLabel(
              padding: 3,
              labelExtendSize: 72,
              interval: 1,
              style: LabelStyle(textStyle: TextStyle(color: Color(0xff777777), fontSize: 8)),
            ),
          ),
        ],
      ),
      site,
      unit,
    );
  }
}

const _labels = AxisLabel(
  padding: 4,
  style: LabelStyle(textStyle: TextStyle(color: Color(0xff777777), fontSize: 9)),
);

class _SiteView extends GridCoordView {
  _SiteView(super.context, super.coord, this.site, this.unit);

  final String site;
  final double unit;

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final xAxis = axisViewList.where((axis) => axis.axisDim.isX).firstOrNull;
    final yAxis = axisViewList.where((axis) => axis.axisDim == AxisDim.y).firstOrNull;
    layoutParams
      ..leftPadding = -(yAxis?.width ?? 0)
      ..bottomPadding = -(xAxis?.height ?? 0);
    super.onLayout(reason, changed, bounds);
  }

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    canvas.drawRect(
      windowBox,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0xff7f7f7f),
    );
    _caption(canvas, site, windowBox.centerRight.translate(5, 0), Alignment.centerLeft);
    if (site == _sites.first) {
      _caption(
        canvas,
        'variety',
        Offset(-118 * unit, windowBox.center.dy),
        Alignment.center,
        angle: const Angle.degrees(-90),
      );
    }
    if (site == _sites[3]) {
      _caption(
        canvas,
        'site',
        Offset(width + 117 * unit, windowBox.center.dy),
        Alignment.center,
        angle: const Angle.degrees(-90),
      );
    }
  }

  void _caption(
    Canvas2 canvas,
    String text,
    Offset position,
    Alignment align, {
    Angle angle = Angle.zero,
  }) {
    final caption = Text2(
      text: text,
      align: align,
      alignPoint: position,
      labelStyle: LabelStyle(
        rotate: angle,
        textStyle: const TextStyle(fontSize: 9, color: Color(0xff777777)),
      ),
    );
    caption.draw(canvas, null);
    caption.dispose();
  }
}
