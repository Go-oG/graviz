import 'dart:async';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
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

  testWidgets('异步取数期间销毁 Context 不会在 dispose 后继续提交数据或泄漏订阅', (tester) async {
    final gate = Completer<List<Map<String, Object>>>();
    final provider = _AsyncDataProvider(gate);
    final mark = _buildPointMark(provider);
    final controller = ChartController();

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(ChartOption(marks: [mark]), controller: controller)),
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
    context.dispatchAction(
      context,
      SetFilterAction(filterId: 'pass-all', marks: [mark], filter: (_, _, _) => true),
    );
    expect(identical(context.dataManager.markDataMap[mark], beforeFrame), isTrue);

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
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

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
