import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final helixGeneExample = ExampleItem(
  '基因螺旋图',
  'assets/previews/charts/helix/helix_gene.webp',
  sourceCode: exampleSources['charts/helix/helix_gene.dart']!,
  option: _helixGene(),
);

ChartOption _helixGene() {
  const coordId = 'gene-helix';
  final data = _helixGeneData();
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        coordId: coordId,
        clip: false,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'time',
            accessor: (row, _) => row['time'],
            scale: ScaleSpec(
              type: ScaleType.band,
              domains: [for (var hour = 0; hour < _wtLogFpkm.length; hour++) '${hour}h'],
              innerPadding: 0.12,
              outerPadding: 0.06,
            ),
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'group',
            accessor: (row, _) => row['group'],
            scale: const ScaleSpec(
              type: ScaleType.band,
              domains: ['WT', 'KO'],
              innerPadding: 0,
              outerPadding: 0,
            ),
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'logFPKM',
            accessor: (row, _) => row['logFPKM'],
            scale: const ScaleSpec(
              type: ScaleType.color,
              domains: [1.55, 2.8],
              ranges: [Color(0xFFFFFFFF), Color(0xFFEC4839)],
              colorInterpolator: RgbInterpolator(),
            ),
          ),
        ],
        dataProvider: ConstDataProvider(data, idGetter: (row) => '${row['time']}:${row['group']}'),
        animation: const AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
        tooltip: _geneTooltip(),
      ),
    ],
    coord: [
      Helix(
        id: coordId,
        padding: const EdgeInsets.fromLTRB(44, 8, 12, 16),
        startAngle: const Angle.degrees(36),
        sweepAngle: const Angle.degrees(1134),
        innerRadius: const Num.percent(0.30),
        outerRadius: const Num.percent(0.92),
      ),
    ],
    composition: SpaceFlex(
      children: [
        FlexItem(composition: SpaceLayer(children: const []), ratio: 0.22),
        FlexItem(composition: CoordComposition(coordId), ratio: 0.78),
      ],
    ),
    legend: helixLegend('logFPKM', const [1.6, 1.8, 2, 2.2, 2.4, 2.6]),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}

List<Map<String, Object>> _helixGeneData() {
  final data = <Map<String, Object>>[];
  for (var i = 0; i < _wtLogFpkm.length; i += 1) {
    final time = '${i}h';
    data.add({'time': time, 'group': 'WT', 'logFPKM': _wtLogFpkm[i]});
    data.add({'time': time, 'group': 'KO', 'logFPKM': _koLogFpkm[i]});
  }
  return data;
}

Tooltip _geneTooltip() {
  return Tooltip(
    item: TooltipItemSpec.mapper((context, view, element, tooltip) {
      final leaf = element as LeafElement;
      final group = leaf.datum.rowDimData(Dim.y)?.toString() ?? '';
      final value = leaf.datum.rowDimData(Dim.style);
      final desc = value is num ? value.toStringAsFixed(2) : value?.toString() ?? '';
      return TooltipItem(
        title: '组别: $group',
        desc: 'log(FPKM): $desc',
        value: value,
        element: leaf,
        markIndex: leaf.datum.markIndex,
        shape: leaf.generateShapeType(),
        style: leaf.style,
        titleStyle: tooltip.getTitleStyle(context),
        descStyle: tooltip.getItemDescStyle(context),
      );
    }),
  );
}

const List<double> _wtLogFpkm = [
  1.8140131752654065,
  2.177263657912707,
  2.1975246042290815,
  2.105584898658296,
  1.954246855132352,
  2.2427746567164313,
  2.2850422177933862,
  2.0365148650438294,
  2.0285101743501457,
  2.1955969416776715,
  2.0679169380757365,
  2.112798736157293,
  2.286005663941988,
  2.2007786953968047,
  2.267267970531687,
  2.410558285395229,
  2.3942806032496655,
  2.184556474047989,
  2.3131204945123196,
  2.1287049481015385,
  2.283967354167302,
  2.284055955734499,
  2.1636462232826195,
  2.2718380816260897,
  2.294181556550539,
  2.2492266580504063,
  2.091417185283366,
  2.064071416930237,
  2.2813328259815537,
  2.0776118607474054,
  2.2230263401060224,
  2.138455838963505,
  1.7935884024190538,
  1.7966835918792676,
  1.9989578498142304,
  1.9984186605399674,
  1.6799197862476365,
  1.997346483772926,
  1.8729622463739193,
  1.853946518501632,
  1.7304686348553588,
  1.7588909613325094,
  1.9091848077028999,
  1.7403086116885047,
  1.5654722348013606,
  1.649646784935531,
  1.613037691922424,
  1.6554785995619503,
  1.821237080508471,
  1.6960482251799476,
  1.6550146086673418,
  1.8691755363420564,
  1.8730044797424827,
  1.9064942141243706,
  1.7394325354218463,
  1.9570362982451308,
  1.943246676866806,
  1.8199277719219689,
  1.9313136571521343,
  1.9992642791776085,
  1.7903693767204036,
  1.8716901992770614,
  1.820266071215868,
  2.1296676886523604,
  2.1187682451240177,
  2.163256293165182,
  1.9340000964404174,
  1.9682864379297942,
  2.231837841470595,
  1.97611994300626,
  2.001842997479958,
  2.416399532347796,
];

const List<double> _koLogFpkm = [
  2.2198402692758252,
  2.3062369312326414,
  2.3945573650283705,
  2.499457487316031,
  2.5988372702547067,
  2.2860636648271875,
  2.630560564760379,
  2.535488082835198,
  2.6414036229183915,
  2.5834460590194994,
  2.3867912872628656,
  2.6536810436564116,
  2.498147889851691,
  2.6582404724576008,
  2.6218536582854703,
  2.506324619697522,
  2.664433601165155,
  2.7843006634025427,
  2.669960673366546,
  2.7784354008605785,
  2.573720106158998,
  2.502971426244769,
  2.4804481990797536,
  2.651386891723737,
  2.647299380134005,
  2.536808433766441,
  2.4177647561520956,
  2.256710045159257,
  2.2624085320010847,
  2.3710497508401644,
  2.157017230384828,
  2.21296498503446,
  2.138101435139308,
  2.3219508968666016,
  2.0909132241394217,
  2.0371861096878803,
  2.1360878756270405,
  2.044951278133166,
  2.0414559739671994,
  2.187861294179608,
  1.9819697388808695,
  2.0406830029056833,
  2.2365174887177304,
  2.0356665756011174,
  1.913788534474667,
  2.189496597578511,
  1.9881322001831556,
  2.1106031445461646,
  2.0262511789729376,
  1.9278819207152476,
  2.1431405740312757,
  2.1070232386507737,
  1.9646936489763487,
  1.9869273311085596,
  2.1160914098721832,
  1.9572825534411415,
  2.241297694687445,
  2.0532313607201336,
  2.316003004957866,
  2.1500617455640603,
  2.3357188562150966,
  2.1617838332228234,
  2.2888350198154357,
  2.4403229464119467,
  2.202706048992337,
  2.522480207093273,
  2.3070453577967536,
  2.357346485672608,
  2.551715985814007,
  2.3662322192350422,
  2.5031411176885188,
  2.5848087525971373,
];
