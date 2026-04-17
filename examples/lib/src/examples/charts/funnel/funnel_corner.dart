import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final funnelCornerExample = ExampleItem(
  '圆角漏斗图',
  'assets/previews/charts/funnel/funnel_corner.png',
  sourceCode: exampleSources['charts/funnel/funnel_corner.dart']!,
  option: shared.funnelChart(
    shared.funnelBands(_stages),
    stageCount: _stages.length,
    padding: shared.compactPadding,
    colors: shared.pyramidColors,
    corner: const Corner.only(topRight: 5, bottomRight: 10, bottomLeft: 15),
  ),
);

const _stages = [
  (name: '浏览网站', value: 50000),
  (name: '访问人数', value: 30000),
  (name: '放入购物车', value: 35000),
  (name: '生成订单', value: 25000),
  (name: '支付订单', value: 15000),
  (name: '完成交易', value: 8000),
];
