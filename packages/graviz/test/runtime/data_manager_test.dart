import 'dart:async';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  test('单行原始值按需转为同一份可变列表，兼容列表型数据和多行输入', () {
    final value = [1, 2];
    final row = DataRow.of(index: 0, rawData: value);
    expect(row.firstRawDataOf, same(value));
    final rows = row.rawData;
    expect(rows.single, same(value));
    rows[0] = 3;
    expect(row.firstRawDataOf, 3);
    expect(row.rawData, same(rows));
    rows.clear();
    expect(row.firstRawDataOf, isNull);
    final empty = DataRow.of(index: 1);
    expect(empty.firstRawDataOf, isNull);
    empty.rawData.add(4);
    expect(empty.firstRawDataOf, 4);
    expect(DataRow(index: 2, rawData: value).rawData, same(value));
  });

  testWidgets('整轴映射与逐行映射一致，重复值不共享可变列表', (tester) async {
    final mark = _xyPoint(constData([(0, 0), (1, 10)]));
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;
    final channel = context.channelOf(mark, Dim.y)! as PositionChannel;
    final scale = context.scaleOf(mark, Dim.y)!;
    final values = <Object?>[
      1,
      1,
      1.0,
      -0.0,
      0,
      2049,
      null,
      double.nan,
      [2, 3],
      4,
    ];
    final datums = List.generate(values.length, (i) {
      final row = DataRow(index: i)..[Dim.y] = values[i];
      if (i == values.length - 1) row[Dim.y0] = -1;
      return Datum('$i', mark: mark, markIndex: 0, index: i, rowData: row..freeze());
    });
    channel.fillDatumAttr(context, mark, datums);
    expect(datums[0].yList, isNot(same(datums[1].yList)));
    for (final datum in datums) {
      final bulk = datum.yList;
      channel.applySingle(context, mark, datum, scale);
      expect(bulk, datum.yList);
      for (var i = 0; i < bulk.length; i++) {
        expect(bulk[i].value, same(datum.yList[i].value));
      }
    }
    await _disposeChart(tester, controller);
  });

  test('坐标提取保留区间优先级、嵌套值顺序和空端点', () {
    final row = DataRow(index: 0)..[Dim.x] = 3;
    final values = row.resolvePosValues(true);
    expect(values, [3]);
    row[Dim.x0] = [
      1,
      [null, 2],
    ];
    expect(values, [1, 2, 3]);
    row[Dim.x1] = null;
    expect(row.resolvePosValues(true), [1, 2]);
    row.remove(Dim.x0);
    row[Dim.x1] = 4;
    row.freeze();
    expect(row.resolvePosValues(true), [3, 4]);
    expect(row.resolvePosValues(false), isEmpty);
  });

  testWidgets('默认点图只编码变更行，共享轴扩张和收缩与全量计算一致', (tester) async {
    var encoded = 0;
    final source = constData([(0, 0), (1, 10), (2, 20)]);
    final mark = _xyPoint(source, onEncode: () => encoded++);
    final other = _xyPoint(constData([(1, 15)]));
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark, other], interactions: const []));
    final context = controller.context!;
    final manager = context.dataManager;
    final nodes = manager.markNodes(mark);
    final sibling = manager.markNodes(other);
    final last = nodes.last.datum;
    final x = last.xList;
    final otherX = sibling.single.datum.xList;
    final scale = context.scaleOf(mark, Dim.x);
    final oldY = sibling.single.datum.pickY()!.value;
    expect(last.id, '${mark.runtimeType}:Mark:2\$20');
    expect(context.legendManager.legends, isEmpty);

    for (final y in [7, 500, 9]) {
      encoded = 0;
      source.setAt(1, (1, y));
      await manager.flushNow();
      expect(encoded, 1);
      expect(manager.markNodes(mark), same(nodes));
      expect(manager.markNodes(other), same(sibling));
      expect(context.scaleOf(mark, Dim.x), same(scale));
      expect(nodes.last.datum, same(last));
      expect(last.xList, same(x));
      expect(sibling.single.datum.xList, same(otherX));
      expect(sibling.single.datum.pickY()!.value, y == 500 ? lessThan(oldY) : equals(oldY));
      final changed = nodes.elementAt(1).datum;
      expect(changed.yList.single.value, y);
      expect((changed.width, changed.height, changed.series?.index, changed.series?.value), (6, 6, 0, ''));
      expect(context.legendManager.legends, isEmpty);
    }

    List<Object> snapshot() => [
      for (final m in [mark, other])
        for (final d in manager.markDatums(m))
          (d.id, d.xList.single, d.yList.single, d.width, d.height, d.series?.index, d.series?.value),
    ];
    final incremental = snapshot();
    await manager.fullCompute();
    expect(snapshot(), incremental);
    await _disposeChart(tester, controller);
  });

  testWidgets('显式离散图例沿用原始 x，修改 y 极值保留选择且不重新格式化', (tester) async {
    var formatted = 0;
    final source = constData([(0, 0), (1, 10), (2, 20)]);
    final mark = _xyPoint(source);
    final legend = Legend(
      formatter: (key) {
        formatted++;
        return key.toString();
      },
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], legend: legend, interactions: const []));
    final context = controller.context!;
    final items = context.legendManager.legends;
    expect(items.map((item) => item.seriesKey.value), [0, 1, 2]);
    final selected = items.first..setDisabled(true);
    formatted = 0;
    source.setAt(1, (1, 500));
    await context.dataManager.flushNow();
    expect(formatted, 0);
    expect(items.first, same(selected));
    source.setAt(1, (3, 500));
    await context.dataManager.flushNow();
    expect(items.map((item) => item.seriesKey.value), [0, 3, 2]);
    expect(items.first.disabled, isTrue);
    await _disposeChart(tester, controller);
  });

  testWidgets('显式连续 y 图例及根据缩放位置过滤的节点随极值一起更新', (tester) async {
    final source = constData([(0, 0), (1, 10), (2, 20)]);
    final mark = _xyPoint(source);
    const legend = Legend(
      type: LegendType.continuous,
      continuous: ContinuousLegendSpec(dim: Dim.y),
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], legend: legend, interactions: const []));
    final context = controller.context!;
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'high',
        marks: [mark],
        filter: (_, _, datum) => datum.pickY()!.value > 0.5,
      ),
    );
    expect(context.dataManager.markNodes(mark).last.datum.index, 2);
    source.setAt(1, (1, 500));
    await context.dataManager.flushNow();
    expect(context.legendManager.continuousLegend!.max, context.scaleOf(mark, Dim.y)!.domain.last);
    final visible = context.dataManager.markNodes(mark).single.datum;
    expect((visible.index, visible.width, visible.series?.index), (1, 6, 0));
    await _disposeChart(tester, controller);
  });

  testWidgets('变换前的快照只复制被改写的行，保留原始顺序', (tester) async {
    final source = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 1, 'series': 'A'},
      {'x': 1, 'y': 2, 'series': 'B'},
    ]);
    final mark = _buildPointMark(
      source,
      transforms: [
        const ReverseMarkTransform(),
        MapMarkTransform((row) {
          if (row.index == 0) row[Dim.y] = 10;
          return row;
        }),
      ],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final frame = controller.context!.dataManager.markDataMap[mark]!;
    expect(frame.beforeAdjustRowDatas.map((row) => row[Dim.y]), [1, 2]);
    expect(frame.rowDatas.map((row) => row[Dim.y]), [2, 10]);
    expect(frame.beforeAdjustRowDatas.last, same(frame.rowDatas.first));
    await _disposeChart(tester, controller);
  });

  testWidgets('flushNow 等待派生数据源完成异步转换和提交', (tester) async {
    final source = constData<int>([1]);
    final gate = Completer<void>();
    final derived = TransformDataProvider<int, Map<String, Object>>(
      source: source,
      converter: (values) async {
        if (values.length > 1) await gate.future;
        return [
          for (final value in values) {'x': value, 'y': value},
        ];
      },
    );
    final mark = _RangePatchPointMark(derived);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final manager = controller.context!.dataManager;
    source.add(2);
    final flushed = manager.flushNow().then((_) => manager.markDatums(mark).length);
    await tester.pump();
    gate.complete();
    expect(await flushed, 2);
    await _disposeChart(tester, controller);
    derived.dispose();
    source.dispose();
  });

  testWidgets('嵌套分面订阅源数据，普通坐标的数据变化不重建分面', (tester) async {
    final source = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 1, 'series': 'A'},
    ]);
    final other = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 2, 'series': 'B'},
    ]);
    final facet = Cartesian();
    final plain = Cartesian();
    final mark = _buildPointMark(source)..coordId = facet.id;
    final sibling = _buildPointMark(other)..coordId = plain.id;
    final option = ChartOption(
      coord: [facet, plain],
      marks: [mark, sibling],
      composition: SpaceFlex(
        children: [
          FlexItem(
            composition: SpaceLayer(
              children: [
                LayerItem(
                  child: FacetRect(fieldX: const CompositionField('series'), coord: [facet.id]),
                ),
              ],
            ),
          ),
          FlexItem(composition: CoordComposition(plain.id)),
        ],
      ),
      interactions: const [],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, option);
    final context = controller.context!;
    final initial = context.marks;
    expect(initial, hasLength(2));
    other.add({'x': 1, 'y': 3, 'series': 'B'});
    await context.dataManager.flushNow();
    expect(context.marks, same(initial));
    source.add({'x': 1, 'y': 4, 'series': 'C'});
    await context.dataManager.flushNow();
    expect(context.marks, hasLength(3));
    expect(context.marks.map(context.dataManager.markDatums).expand((rows) => rows), hasLength(4));
    await _disposeChart(tester, controller);
  });

  testWidgets('过滤时只编码变更行，按完整帧重新筛选并保留旧帧原始数据', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      List.generate(6, (i) => {'x': i, 'y': i}),
    );
    var encoded = 0;
    final mark = _RangePatchPointMark(
      provider,
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
        Encoder.of(
          dim: Dim.y,
          accessor: (row, _) {
            encoded++;
            return row['y'];
          },
        ),
      ],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;
    final manager = context.dataManager;
    final frame = manager.markDataMap[mark]!;
    final scale = context.scaleOf(mark, Dim.y);
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'high',
        marks: [mark],
        filter: (_, _, d) => (d.rowDimData(Dim.y) as int) > 2,
      ),
    );
    final before = manager.markNodes(mark).toList();
    encoded = 0;
    provider.setAt(1, {'x': 1, 'y': 3});
    provider.setAt(4, {'x': 4, 'y': 2});
    await manager.flushNow();
    expect(encoded, 2);
    expect(context.scaleOf(mark, Dim.y), same(scale));
    expect(frame.providerRawDatas[1]['y'], 1);
    expect(manager.markNodes(mark).map((n) => n.datum.index), [1, 3, 5]);
    expect(manager.markNodes(mark).elementAt(1), same(before.first));
    expect(manager.markNodes(mark).last, same(before.last));
    expect(manager.markDatums(mark).first.yList, isNotEmpty);
    context.dispatchAction(context, ClearFilterAction(filterId: 'high'));
    expect(manager.markNodes(mark).map((n) => n.datum.rowDimData(Dim.y)), [0, 3, 2, 3, 2, 5]);
    await _disposeChart(tester, controller);
  });

  testWidgets('共享比例尺刷新时后置变换和图例仍读取未裁剪的输入', (tester) async {
    final source = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 1, 'series': 'A'},
      {'x': 1, 'y': 2, 'series': 'B'},
      {'x': 2, 'y': 3, 'series': 'C'},
    ]);
    final mark = _buildPointMark(
      source,
      transforms: [
        SelectYTransform(selector: (group, _) => group.skip(1).toList()),
      ],
    );
    final other = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 2, 'series': 'B'},
    ]);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark, _buildPointMark(other)], interactions: const []));
    final context = controller.context!;
    expect(context.dataManager.markDatums(mark), hasLength(2));
    other.add({'x': 1, 'y': 20, 'series': 'C'});
    await context.dataManager.flushNow();
    expect(context.dataManager.markDatums(mark).map((d) => d.index), [1, 2]);
    expect(context.legendManager.legendMap.keys.map((key) => key.value), ['A', 'B', 'C']);
    await _disposeChart(tester, controller);
  });

  testWidgets('重复业务 ID 的每一行都参与值域统计和区间更新', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      [
        {'x': 0, 'y': 10},
        {'x': 1, 'y': 100},
        {'x': 2, 'y': 20},
      ],
      idGetter: (_) => 'shared',
    );
    final mark = _RangePatchPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;
    final tracker = context.channelOf(mark, Dim.y)!.tracker;
    expect(tracker.values, [10, 100]);

    provider.replaceRange(0, 2, [
      {'x': 0, 'y': 40},
      {'x': 1, 'y': 80},
    ]);
    await tester.pump();
    await context.dataManager.flushNow();
    expect(tracker.values, [20, 80]);
    await _disposeChart(tester, controller);
  });

  testWidgets('PostScaled 筛掉的行在下次全量取数后不会残留在值域', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10, 'series': 'A'},
      {'x': 1, 'y': 100, 'series': 'A'},
    ]);
    final mark = _buildPointMark(provider, transforms: [const SelectYTransform(selector: MarkSelectors.first)]);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;
    final tracker = context.channelOf(mark, Dim.y)!.tracker;
    expect(context.dataManager.markDatums(mark), hasLength(1));
    expect(tracker.values, [10, 100]);

    provider.setAt(1, {'x': 1, 'y': 30, 'series': 'A'});
    await tester.pump();
    await context.dataManager.flushNow();
    expect(tracker.values, [10, 30]);
    await _disposeChart(tester, controller);
  });

  testWidgets('只修改 y 时保持分类 x 的顺序和未修改行的属性', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 'A', 'y': 10},
      {'x': 'B', 'y': 20},
      {'x': 'C', 'y': 30},
    ]);
    final mark = _RangePatchPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;
    final firstX = context.dataManager.markDatums(mark).first.xList;
    provider.setAt(1, {'x': 'B', 'y': 25});
    await tester.pump();
    await context.dataManager.flushNow();
    expect(context.channelOf(mark, Dim.x)!.tracker.values, ['A', 'B', 'C']);
    expect(context.legendManager.legendMap.keys.map((key) => key.value), ['A', 'B', 'C']);
    expect(context.dataManager.markDatums(mark).first.xList, same(firstX));

    provider.setAt(1, {'x': 'D', 'y': 25});
    await tester.pump();
    await context.dataManager.flushNow();
    expect(context.channelOf(mark, Dim.x)!.tracker.values, ['A', 'D', 'C']);
    expect(context.legendManager.legendMap.keys.map((key) => key.value), ['A', 'D', 'C']);
    await _disposeChart(tester, controller);
  });

  testWidgets('比例尺不变时跳过共享比例尺的无变换兄弟 Mark，变化时仍同步', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10},
      {'x': 1, 'y': 20},
      {'x': 2, 'y': 30},
    ]);
    final mark = _RangePatchPointMark(provider);
    final other = _RangePatchPointMark(
      ConstDataProvider([
        {'x': 1, 'y': 15},
      ]),
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark, other], interactions: const []));
    final context = controller.context!;
    final scale = context.scaleOf(mark, Dim.y);
    final nodes = context.dataManager.markNodes(other);
    final oldY = nodes.single.datum.yList;
    provider.setAt(1, {'x': 1, 'y': 25});
    await tester.pump();
    await context.dataManager.flushNow();
    expect(context.scaleOf(mark, Dim.y), same(scale));
    expect(context.dataManager.markNodes(other), same(nodes));
    expect(nodes.single.datum.yList, same(oldY));

    provider.setAt(1, {'x': 1, 'y': 500});
    await tester.pump();
    await context.dataManager.flushNow();
    expect(nodes.single.datum.yList, isNot(same(oldY)));
    await _disposeChart(tester, controller);
  });

  testWidgets('默认数据源修改后立即 flushNow 能读到新值', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10},
    ]);
    final mark = _RangePatchPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final manager = controller.context!.dataManager;
    provider.setAt(0, {'x': 0, 'y': 50});
    await manager.flushNow();
    expect(manager.markDatums(mark).single.rowDimData(Dim.y), 50);
    await _disposeChart(tester, controller);
  });

  testWidgets('flushNow 等待同一数据源上连续 batch 的全部提交', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      List.generate(6, (i) => {'x': i, 'y': i}),
    );
    final mark = _RangePatchPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final manager = controller.context!.dataManager;
    for (var i = 0; i < provider.length; i++) {
      provider.batch(() => provider.setAt(i, {'x': i, 'y': 10 + i}));
    }
    await manager.flushNow();
    expect(manager.markDatums(mark).map((d) => d.rowDimData(Dim.y)), [10, 11, 12, 13, 14, 15]);
    await _disposeChart(tester, controller);
  });

  testWidgets('区间取数失败保留旧帧，下一次提交补齐此前失败的行', (tester) async {
    var fail = false;
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10},
      {'x': 1, 'y': 20},
    ]);
    final mark = _RangePatchPointMark(
      provider,
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
        Encoder.of(
          dim: Dim.y,
          accessor: (row, index) {
            if (fail && index == 0) throw StateError('test');
            return row['y'];
          },
        ),
      ],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final manager = controller.context!.dataManager;
    final original = manager.markDataMap[mark];
    fail = true;
    provider.setAt(0, {'x': 0, 'y': 15});
    await manager.flushNow();
    expect(manager.markDataMap[mark], same(original));

    fail = false;
    provider.setAt(1, {'x': 1, 'y': 25});
    await manager.flushNow();
    expect(manager.markDatums(mark).map((d) => d.rowDimData(Dim.y)), [15, 25]);
    await _disposeChart(tester, controller);
  });

  testWidgets('rangePatch 保留非脏区间 Datum 缩放属性且后续运行时过滤不丢失节点', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      List.generate(10, (i) => {'id': 'p$i', 'series': i.isEven ? 'A' : 'B', 'x': i, 'y': i * 10}),
      idGetter: (row) => row['id']! as String,
    );
    final mark = _RangePatchPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));

    final context = controller.context!;
    final beforeDatums = context.dataManager.allMarkDatums(mark).toList();
    final beforeNodes = context.dataManager.markNodes(mark).toList();
    expect(beforeDatums, hasLength(10));
    expect(beforeDatums[0].yList, isNotEmpty);

    // 在现有值域 [0, 90] 内更新索引 3（触发 rangePatch，比例尺不变）
    provider.setAt(3, {'id': 'p3', 'series': 'B', 'x': 3, 'y': 55});
    await tester.pump(const Duration(milliseconds: 30));
    await context.dataManager.flushNow();

    final afterDatums = context.dataManager.allMarkDatums(mark).toList();
    final afterNodes = context.dataManager.markNodes(mark).toList();
    expect(afterDatums, hasLength(10));

    // 所有 10 个 Datum 均保持完整的缩放后属性，且非脏区间直接复用旧 Datum 和旧节点
    for (var i = 0; i < 10; i++) {
      expect(afterDatums[i].xList, isNotEmpty, reason: 'datum[$i].xList should be populated');
      expect(afterDatums[i].yList, isNotEmpty, reason: 'datum[$i].yList should be populated');
      if (i != 3) {
        expect(identical(afterDatums[i], beforeDatums[i]), isTrue);
        expect(identical(afterNodes[i], beforeNodes[i]), isTrue);
      } else {
        expect((afterDatums[i].origin! as Map<String, Object>)['y'], 55);
        expect(identical(afterNodes[i], beforeNodes[i]), isTrue, reason: 'same id node should be reused');
      }
    }

    // 紧接着应用运行时过滤：此前因非脏区间 Datum 属性为空会导致过滤后图形消失
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'series-a',
        marks: [mark],
        filter: (_, _, datum) => (datum.origin! as Map<String, Object>)['series'] == 'A',
      ),
    );
    final filteredDatums = context.dataManager.markDatums(mark).toList();
    expect(filteredDatums, hasLength(5));
    for (final datum in filteredDatums) {
      expect(datum.xList, isNotEmpty);
      expect(datum.yList, isNotEmpty);
    }

    await _disposeChart(tester, controller);
  });

  testWidgets('rangePatch 触发比例尺变化时自动回退全量属性重算', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      List.generate(6, (i) => {'id': 'p$i', 'series': 'A', 'x': i, 'y': i * 10}),
      idGetter: (row) => row['id']! as String,
    );
    final mark = _buildPointMark(provider);
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));

    final context = controller.context!;
    final oldYOfIndex5 = context.dataManager.allMarkDatums(mark).elementAt(5).pickY()!.value;

    // 把索引 2 的 y 拉大到 500，强制比例尺 domain 扩张
    provider.setAt(2, {'id': 'p2', 'series': 'A', 'x': 2, 'y': 500});
    await tester.pump(const Duration(milliseconds: 30));
    await context.dataManager.flushNow();

    final newYOfIndex5 = context.dataManager.allMarkDatums(mark).elementAt(5).pickY()!.value;
    expect(newYOfIndex5, lessThan(oldYOfIndex5));

    await _disposeChart(tester, controller);
  });

  testWidgets('Radar 坐标系行展开场景禁用 rangePatch 并正确更新所有展开轴数据', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      [
        {'id': 'r0', 'name': 'A', 'a': 10, 'b': 20, 'c': 30},
        {'id': 'r1', 'name': 'B', 'a': 40, 'b': 50, 'c': 60},
      ],
      idGetter: (row) => row['id']! as String,
    );
    final radar = Radar(
      axes: [
        RadarAxis(name: 'a', accessor: (raw, _) => (raw! as Map<String, Object>)['a']),
        RadarAxis(name: 'b', accessor: (raw, _) => (raw! as Map<String, Object>)['b']),
        RadarAxis(name: 'c', accessor: (raw, _) => (raw! as Map<String, Object>)['c']),
      ],
    );
    final mark = _RangePatchPointMark(
      provider,
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['name']),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['a']),
      ],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(coord: [radar], marks: [mark], interactions: const []));

    final context = controller.context!;
    expect(context.dataManager.allMarkDatums(mark), hasLength(6));

    // 修改原始第 2 条记录（对应展开后的索引 3, 4, 5），Radar 必须禁用 rangePatch 并更新全部展开节点
    provider.setAt(1, {'id': 'r1', 'name': 'B', 'a': 15, 'b': 25, 'c': 35});
    await tester.pump(const Duration(milliseconds: 30));
    await context.dataManager.flushNow();

    final datums = context.dataManager.allMarkDatums(mark).toList();
    final nodes = context.dataManager.markNodes(mark).toList();
    expect(datums, hasLength(6));
    expect(nodes, hasLength(6));
    expect(datums.sublist(3).map((d) => d.rowDimData(Dim.y)), [15, 25, 35]);
    expect(nodes.sublist(3).map((n) => n.datum.rowDimData(Dim.y)), [15, 25, 35]);
    for (final datum in datums) {
      expect(datum.yList, isNotEmpty);
    }

    await _disposeChart(tester, controller);
  });

  testWidgets('无 Channel 的 Mark 在兄弟 Mark 构建比例尺时不会被遗漏', (tester) async {
    final p1 = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10},
      {'x': 1, 'y': 20},
    ]);
    final p2 = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 1},
    ]);
    final markWithChannels = PointMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
      ],
      dataProvider: p1,
      animation: null,
    );
    final channelLessMark = PointMark<Map<String, Object>>(
      encoders: const [],
      dataProvider: p2,
      animation: null,
    );
    final controller = ChartController();
    await _pumpChart(
      tester,
      controller,
      ChartOption(marks: [markWithChannels, channelLessMark], interactions: const []),
    );

    final context = controller.context!;
    expect(context.dataManager.markDatums(channelLessMark), hasLength(1));
    expect(context.dataManager.markNodes(channelLessMark), hasLength(1));

    p2.add({'x': 1, 'y': 2});
    await tester.pump(const Duration(milliseconds: 30));
    await context.dataManager.flushNow();

    expect(context.dataManager.markDatums(channelLessMark), hasLength(2));
    expect(context.dataManager.markNodes(channelLessMark), hasLength(2));

    await _disposeChart(tester, controller);
  });

  testWidgets('同帧混合 fullDirty 与 rangeDirty 合并为单趟管线且跨 Mark Transform 可见最新数据', (tester) async {
    final pA = ConstDataProvider<Map<String, Object>>(
      [
        {'id': 'a0', 'series': 'A', 'x': 0, 'y': 10},
        {'id': 'a1', 'series': 'A', 'x': 1, 'y': 20},
      ],
      idGetter: (row) => row['id']! as String,
    );
    final pB = ConstDataProvider<Map<String, Object>>(
      [
        {'id': 'b0', 'series': 'B', 'x': 0, 'y': 15},
        {'id': 'b1', 'series': 'B', 'x': 1, 'y': 25},
      ],
      idGetter: (row) => row['id']! as String,
    );
    late final PointMark<Map<String, Object>> markB;
    final observedBValues = <Object?>[];
    final spyTransform = _CrossMarkObserverTransform(
      targetMark: () => markB,
      onObserve: (frame) {
        observedBValues.add(frame?.datumList.first.rowDimData(Dim.y));
      },
    );
    final markA = _buildPointMark(pA, transforms: [spyTransform]);
    markB = _buildPointMark(pB);

    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [markA, markB], interactions: const []));
    final context = controller.context!;
    observedBValues.clear();

    var legendActionCount = 0;
    final sub = context.actionDispatcher.addHandler(
      ProxyActionHandler(
        actionTypes: const [LegendAction],
        call: (_, _) {
          legendActionCount++;
          return HandleResult.continuance;
        },
      ),
    );
    addTearDown(sub.dispose);

    // 同一合并周期内同时触发 A 的结构变化（fullDirty）和 B 的区间更新（rangeDirty）
    pA.add({'id': 'a2', 'series': 'A', 'x': 2, 'y': 18});
    pB.setAt(0, {'id': 'b0', 'series': 'B', 'x': 0, 'y': 19});
    await tester.pump(const Duration(milliseconds: 30));
    await context.dataManager.flushNow();

    // A 的跨 Mark Transform 只应被调用一次，且看到的是 B 更新后的值 19 而非旧值 15
    expect(observedBValues, [19]);
    // 图例集合未变，不应产生重复的 LegendAction
    expect(legendActionCount, 0);

    await _disposeChart(tester, controller);
  });

  testWidgets('异步 Transform 挂起期间触发 SetFilterAction 不渲染未填充属性并在完成后生效', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      [
        {'id': 'p0', 'series': 'A', 'x': 0, 'y': 10},
        {'id': 'p1', 'series': 'B', 'x': 1, 'y': 20},
      ],
      idGetter: (row) => row['id']! as String,
    );
    Completer<void>? gate;
    final asyncTransform = _GatedPostTransform(() => gate);
    final mark = _buildPointMark(provider, transforms: [asyncTransform]);

    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final context = controller.context!;

    // 开启异步门控并触发数据更新
    gate = Completer<void>();
    provider.add({'id': 'p2', 'series': 'A', 'x': 2, 'y': 30});
    await tester.pump(const Duration(milliseconds: 30));

    // 此时管线挂起在 onPostScaled 中，派发过滤 Action 不应把半成品暴露到 markNodes
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'only-a',
        marks: [mark],
        filter: (_, _, datum) => (datum.origin! as Map<String, Object>)['series'] == 'A',
      ),
    );
    expect(context.dataManager.markNodes(mark), hasLength(2));

    // 放行异步 Transform，延迟的过滤刷新应自动生效且全部 Datum 已填充缩放属性
    gate.complete();
    await tester.pumpAndSettle();

    final visible = context.dataManager.markDatums(mark).toList();
    expect(visible, hasLength(2));
    expect(visible.map((d) => (d.origin! as Map<String, Object>)['id']), ['p0', 'p2']);
    for (final datum in visible) {
      expect(datum.xList, isNotEmpty);
      expect(datum.yList, isNotEmpty);
    }

    await _disposeChart(tester, controller);
  });

  testWidgets('异步 PostScaled 期间销毁图表不会写回已释放的数据帧', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 0, 'y': 10, 'series': 'A'},
      {'x': 1, 'y': 20, 'series': 'A'},
    ]);
    Completer<void>? gate;
    final mark = _buildPointMark(
      provider,
      transforms: [
        _GatedPostTransform(() => gate),
        const SelectYTransform(selector: MarkSelectors.first),
      ],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));
    final manager = controller.context!.dataManager;
    gate = Completer<void>();
    provider.add({'x': 2, 'y': 30, 'series': 'A'});
    await tester.pump(const Duration(milliseconds: 30));
    expect(manager.allMarkDatums(mark), hasLength(3));
    await _disposeChart(tester, controller);
    gate.complete();
    await tester.pump();
    expect(manager.containsMark(mark), isFalse);
    expect(manager.allMarkDatums(mark), isEmpty);
  });

  testWidgets('共享比例尺重建后保留兄弟 Mark 的带宽变换', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>([
      {'x': 'A', 'y': 1},
      {'x': 'B', 'y': 2},
    ]);
    final mark = _RangePatchPointMark(provider);
    final other = _buildPointMark(
      ConstDataProvider([
        {'x': 'A', 'y': 10, 'series': 'A'},
        {'x': 'B', 'y': 30, 'series': 'A'},
      ]),
      transforms: [const FlexTransform()],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark, other], interactions: const []));
    final context = controller.context!;
    expect((context.scaleOf(mark, Dim.x) as BandScale).flex, [10, 30]);
    provider.setAt(0, {'x': 'A', 'y': 50});
    await context.dataManager.flushNow();
    expect((context.scaleOf(mark, Dim.x) as BandScale).flex, [10, 30]);
    await _disposeChart(tester, controller);
  });

  testWidgets('异步取数期间销毁 Context 不会在 dispose 后继续提交数据或泄漏订阅', (tester) async {
    final gate = Completer<List<Map<String, Object>>>();
    final provider = _AsyncDataProvider(gate);
    final mark = _buildPointMark(provider);
    final controller = ChartController();

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(
          width: 400,
          height: 300,
          child: Chart(ChartOption(marks: [mark]), controller: controller),
        ),
      ),
    );
    await tester.pump();
    final context = controller.context!;

    // 在 provider.init() 尚未完成时销毁图表
    await _disposeChart(tester, controller);
    expect(context.dataManager.isDisposed, isTrue);

    // 随后完成异步请求，不得抛异常，也不得向已销毁的 DataManager/ProviderManager 写回状态
    gate.complete([
      {'id': 'p0', 'series': 'A', 'x': 0, 'y': 10},
    ]);
    await tester.pump();

    expect(context.dataManager.markDataMap, isEmpty);
    expect(context.dataManager.markNodeMap, isEmpty);
    expect(context.dataManager.providerManager.marksOf(provider), isNull);
  });

  testWidgets('DataManager.option 与 Context.updateOption 同步且全通过过滤器零分配复用数据帧', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      [
        {'id': 'p0', 'series': 'A', 'x': 0, 'y': 10},
        {'id': 'p1', 'series': 'B', 'x': 1, 'y': 20},
      ],
      idGetter: (row) => row['id']! as String,
    );
    final mark = _buildPointMark(provider);
    final option1 = ChartOption(marks: [mark], interactions: const []);
    final controller = ChartController();
    await _pumpChart(tester, controller, option1);

    final context = controller.context!;
    final option2 = ChartOption(coord: option1.coord, marks: [mark], interactions: const []);
    context.updateOption(option2);
    expect(identical(context.dataManager.option, option2), isTrue);

    // 全部通过的过滤器应直接复用完整 DataFrame（零分配）
    final beforeFrame = context.dataManager.markDataMap[mark]!;
    final beforeNodes = context.dataManager.markNodes(mark);
    context.dispatchAction(
      context,
      SetFilterAction(filterId: 'pass-all', marks: [mark], filter: (_, _, _) => true),
    );
    expect(identical(context.dataManager.markDataMap[mark], beforeFrame), isTrue);
    expect(context.dataManager.markNodes(mark), same(beforeNodes));

    // 多次读取 markDataMap 返回同一缓存视图实例
    expect(identical(context.dataManager.markDataMap, context.dataManager.markDataMap), isTrue);

    await _disposeChart(tester, controller);
  });

  testWidgets('FacetRect 共享数据源高频变更合并刷新且不残留旧派生订阅', (tester) async {
    final provider = ConstDataProvider<Map<String, Object>>(
      [
        {'facet': 'F1', 'x': 0, 'y': 10},
        {'facet': 'F2', 'x': 0, 'y': 20},
      ],
    );
    final mark = PointMark<Map<String, Object>>(
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
      ],
      dataProvider: provider,
      animation: null,
    );
    final coord = Cartesian();
    final option = ChartOption(
      coord: [coord],
      marks: [mark],
      composition: FacetRect(fieldX: const CompositionField('facet'), coord: [coord.id]),
      interactions: const [],
    );
    final controller = ChartController();
    await _pumpChart(tester, controller, option);
    final context = controller.context!;
    final oldProviders = context.marks.map((m) => m.dataProvider).toList();
    expect(context.marks, hasLength(2));

    // 连续触发多次提交，应合并并收敛到最新状态
    provider.add({'facet': 'F3', 'x': 1, 'y': 30});
    provider.add({'facet': 'F1', 'x': 1, 'y': 15});
    final flushed = context.dataManager.flushNow();
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await flushed;

    expect(context.marks, hasLength(3));
    final totalDatums = context.marks.fold<int>(0, (sum, m) => sum + context.dataManager.markDatums(m).length);
    expect(totalDatums, 4);
    // 旧的派生 TransformDataProvider 已被释放（再向旧 provider 写入应抛 StateError）
    for (final oldProvider in oldProviders) {
      expect(() => oldProvider.add({'facet': 'X', 'x': 0, 'y': 0}), throwsStateError);
    }

    await _disposeChart(tester, controller);
  });
}

PointMark<(int, int)> _xyPoint(DataProvider<(int, int)> source, {void Function()? onEncode}) {
  return PointMark<(int, int)>(
    dataProvider: source,
    encoders: [
      Encoder.of(dim: Dim.x, accessor: (row, _) => row.$1),
      Encoder.of(
        dim: Dim.y,
        accessor: (row, _) {
          onEncode?.call();
          return row.$2;
        },
      ),
    ],
  );
}

PointMark<Map<String, Object>> _buildPointMark(
  DataProvider<Map<String, Object>> provider, {
  List<MarkTransform>? transforms,
}) {
  return PointMark<Map<String, Object>>(
    encoders: [
      Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
      Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
      Encoder.of(dim: Dim.style, fieldName: 'series', accessor: (row, _) => row['series']),
    ],
    dataProvider: provider,
    transforms: transforms,
    animation: null,
  );
}

Future<void> _pumpChart(WidgetTester tester, ChartController controller, ChartOption option) async {
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _disposeChart(WidgetTester tester, ChartController controller) async {
  await tester.pumpWidget(const fw.SizedBox.shrink());
  controller.dispose();
}

final class _CrossMarkObserverTransform extends MarkTransform {
  final Mark Function() targetMark;
  final void Function(DataFrame? frame) onObserve;

  const _CrossMarkObserverTransform({required this.targetMark, required this.onObserve});

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  FutureOr<Iterable<Mark>> onPostScaledComplete(TransformScope scope, Mark mark) {
    onObserve(scope.frameOf(targetMark()));
    return const [];
  }
}

final class _GatedPostTransform extends MarkTransform {
  final Completer<void>? Function() gateProvider;

  const _GatedPostTransform(this.gateProvider);

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  FutureOr<List<Datum>> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) async {
    final gate = gateProvider();
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    return input;
  }
}

final class _AsyncDataProvider extends DataProvider<Map<String, Object>> {
  final Completer<List<Map<String, Object>>> gate;

  _AsyncDataProvider(this.gate);

  @override
  FutureOr<List<Map<String, Object>>> onBuildDataTable() => gate.future;
}

/// 无默认 MarkTransform 且仅含 RangeFillChannel（x/y）的测试用 Mark，用于精确覆盖 rangePatch 快路径
final class _RangePatchPointMark extends PointMark<Map<String, Object>> {
  _RangePatchPointMark(DataProvider<Map<String, Object>> provider, {List<Encoder<Map<String, Object>>>? encoders})
    : super(
        encoders:
            encoders ??
            [
              Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
              Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
            ],
        dataProvider: provider,
        animation: null,
      );

  @override
  List<MarkTransform> postInferenceTransform() => const [];
}
