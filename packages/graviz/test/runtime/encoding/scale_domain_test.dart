import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  test('位置端点按名称解析时保留内置属性', () {
    for (final dim in Dim.posDimSet) {
      expect(Dim.of(dim.name), same(dim));
    }
  });

  test('不同类型的编码器具有对称的相等关系', () {
    final field = Encoder<int>.of(dim: Dim.x, accessor: (value, _) => value);
    final constant = Encoder<int>.valueOf(dim: Dim.x, value: 1);
    const none = NoneEncoder<int>(dim: Dim.x);
    expect(field == constant, isFalse);
    expect(constant == field, isFalse);
    expect({field, constant, none}, hasLength(3));
    expect(field.copy(), field);
    expect(constant.copy(), constant);
  });

  testWidgets('数值分类按出现顺序合并共享轴，更新中间值也重建', (tester) async {
    final first = _point(constData([4, 2, 3, 1]));
    final source = constData([8, 6, 7, 5]);
    final second = _point(source, xScale: const ScaleSpec(type: ScaleType.band));
    final context = await _pump(tester, [first, second]);
    expect(context.scaleOf(first, Dim.x)!.domain, [4, 2, 3, 1, 8, 6, 7, 5]);
    expect(context.dataManager.markDatums(first).every((d) => d.xList.isNotEmpty), isTrue);
    source.setAt(1, 7);
    await context.dataManager.flushNow();
    expect(context.scaleOf(first, Dim.x)!.domain, [4, 2, 3, 1, 8, 7, 5]);
    expect(context.dataManager.markDatums(second).elementAt(1).xList.single.value, 7);
  });

  testWidgets('数值分组、系列、形状和显式序数颜色保留中间分类', (tester) async {
    final mark = _point(
      constData([3, 1, 2, 1]),
      extra: [
        for (final dim in [Dim.group, Dim.series, Dim.shape]) Encoder.of(dim: dim, accessor: (v, _) => v),
        Encoder.of(
          dim: Dim.style,
          accessor: (v, _) => v,
          scale: const ScaleSpec(type: ScaleType.ordinal, ranges: [_red, _green, _blue]),
        ),
      ],
    );
    final context = await _pump(tester, [mark]);
    final row = context.dataManager.markDatums(mark).elementAt(2);
    expect(row.group?.key, 2);
    expect(row.series?.index, 2);
    expect(row.shape, isNotNull);
    expect(row.style?.fillColor, _blue);
  });

  testWidgets('分位数保留重复样本，区间更新会重新计算阈值', (tester) async {
    final source = constData([1, 2, 2, 3, 10]);
    final mark = _point(
      source,
      xScale: const ScaleSpec(type: ScaleType.quantile, ranges: [0, 1]),
    );
    final context = await _pump(tester, [mark]);
    List<num> thresholds() => (context.scaleOf(mark, Dim.x) as QuantileScale).thresholds;
    expect(thresholds(), [2]);
    source.setAt(1, 5);
    await context.dataManager.flushNow();
    expect(thresholds(), [3]);
    expect(context.dataManager.markDatums(mark).elementAt(2).xList.single.pos.value, 0);
  });

  testWidgets('对数轴在非正值存在时跟踪最小正数', (tester) async {
    final source = constData([0, 2, 10, 100]);
    final mark = _point(source, xScale: const ScaleSpec(type: ScaleType.log, nice: false));
    final context = await _pump(tester, [mark]);
    expect(context.scaleOf(mark, Dim.x)!.domain, [2, 100]);
    source.setAt(1, 5);
    await context.dataManager.flushNow();
    expect(context.scaleOf(mark, Dim.x)!.domain, [5, 100]);
  });

  testWidgets('同轴端点与主维度使用相同的显式比例尺绑定', (tester) async {
    final end = Encoder<int>.of(dim: Dim.x1, scaleId: 'interval', accessor: (v, _) => v + 1);
    final mark = _point(constData([1, 2, 3]), extra: [end]);
    final context = await _pump(tester, [mark]);
    final scale = context.scaleManager.get(mark, end);
    expect(scale, isNotNull);
    expect(context.scaleManager.get(mark, mark.encoders.first), same(scale));
  });

  testWidgets('同一个 Mark 替换等维度编码器后重建绑定，未变的通道集复用', (tester) async {
    final mark = _point(constData([1, 2]));
    final other = _point(constData([7]));
    final context = await _pump(tester, [mark, other]);
    final previous = mark.encoders.first;
    final otherChannels = context.encodeManager.channelSet(other);
    final replacement = Encoder<int>.of(dim: Dim.x, accessor: (v, _) => v * 10);
    mark.encoders[0] = replacement;
    await context.dataManager.fullCompute();
    expect(context.encoderOf(mark, Dim.x), same(replacement));
    expect(context.encodeManager.channelSet(other), same(otherChannels));
    expect(context.scaleManager.get(mark, previous), isNull);
    expect(context.scaleManager.get(mark, replacement), isNotNull);
    expect(context.dataManager.markDatums(mark).last.xList.single.value, 20);
  });

  testWidgets('显式共享透明度保留中间值，分组遵循逆序配置', (tester) async {
    final mark = _point(
      constData([1, 3, 2]),
      extra: [
        Encoder.of(dim: Dim.opacity, scaleId: 'alpha', accessor: (v, _) => v / 4),
        Encoder.of(
          dim: Dim.group,
          accessor: (v, _) => v,
          scale: const ScaleSpec(sortDomain: true, reverseDomain: true),
        ),
      ],
    );
    final context = await _pump(tester, [mark]);
    final rows = context.dataManager.markDatums(mark);
    expect(rows.last.opacity, 0.5);
    expect(rows.map((row) => row.group?.index), [2, 0, 1]);
  });

  testWidgets('空数据也可按显式域构建坐标轴，只有输出范围的尺寸暂不推断', (tester) async {
    final mark = _point(
      constData(<int>[]),
      xScale: const ScaleSpec(domains: [1, 9], nice: false),
      extra: [
        Encoder.of(
          dim: Dim.width,
          accessor: (v, _) => v,
          scale: const ScaleSpec(ranges: [1, 10]),
        ),
      ],
    );
    final context = await _pump(tester, [mark]);
    expect(context.scaleOf(mark, Dim.x)?.domain, [1, 9]);
    expect(context.scaleOf(mark, Dim.width), isNull);
  });

  testWidgets('自身极值变化但共享线性轴不变时复用兄弟位置', (tester) async {
    final source = constData([1, 3]);
    final mark = _point(source);
    final other = _point(constData([0, 100]));
    final context = await _pump(tester, [mark, other]);
    final axis = context.scaleOf(mark, Dim.x);
    final positions = context.dataManager.markDatums(other).first.xList;
    source.setAt(1, 4);
    await context.dataManager.flushNow();
    expect(context.scaleOf(mark, Dim.x), same(axis));
    expect(context.dataManager.markDatums(other).first.xList, same(positions));
    expect(context.dataManager.markDatums(mark).last.xList.single.value, 4);
  });

  testWidgets('默认尺寸变换只编码修改行，比例尺变化时与全量结果一致', (tester) async {
    var calls = 0;
    final source = constData(List<int>.generate(1000, (i) => i));
    final mark = _point(
      source,
      extra: [
        Encoder.of(
          dim: Dim.width,
          accessor: (v, _) {
            calls++;
            return v;
          },
          scale: const ScaleSpec(ranges: [2, 20]),
        ),
        Encoder.of(dim: Dim.opacity, accessor: (v, _) => v / 1000),
      ],
    );
    final context = await _pump(tester, [mark]);
    final manager = context.dataManager;
    final first = manager.markDatums(mark).first;
    final before = first.xList;
    for (final value in [50, 1200]) {
      calls = 0;
      source.setAt(1, value);
      await manager.flushNow();
      expect(calls, 1);
      expect(manager.markDatums(mark).first, same(first));
      if (value == 50) expect(first.xList, same(before));
    }
    List<Object> snapshot() => [
      for (final row in manager.markDatums(mark))
        (row.xList.single, row.width, row.height, row.opacity, row.series?.index),
    ];
    final patched = snapshot();
    await manager.fullCompute();
    expect(snapshot(), patched);
  });

  testWidgets('系列与颜色字段不同，图例从当前行的颜色字段映射', (tester) async {
    final mark = _point(
      constData([1, 2, 1]),
      extra: [
        Encoder.of(dim: Dim.series, accessor: (v, _) => 'S$v'),
        Encoder.of(
          dim: Dim.style,
          accessor: (v, _) => 'C$v',
          scale: const ScaleSpec(ranges: [_green, _blue]),
        ),
      ],
    );
    final context = await _pump(tester, [mark]);
    final rows = context.dataManager.markDatums(mark);
    expect(context.legendManager.legends.map((e) => e.style.fillColor), [_green, _blue]);
    expect(rows.first.style, same(rows.last.style));
  });

  testWidgets('其他图层更新后图例不读取已映射的样式作为系列名', (tester) async {
    final mark = _point(
      constData([1, 2]),
      extra: [
        Encoder.of(dim: Dim.style, accessor: (v, _) => 'C$v'),
      ],
    );
    final source = constData([10, 20]);
    final other = _point(source);
    final context = await _pump(tester, [mark, other]);
    final selected = context.legendManager.legends.first..setDisabled(true);
    source.setAt(1, 100);
    await context.dataManager.flushNow();
    expect(context.legendManager.legends.map((item) => item.displayName), ['C1', 'C2']);
    expect(context.legendManager.legends.first, same(selected));
    expect(selected.disabled, isTrue);
  });

  testWidgets('系列名和值域均不变时，局部改色仍同步图例', (tester) async {
    final source = constData([1, 2, 1]);
    final mark = _LocalPoint(source);
    final context = await _pump(tester, [mark]);
    final scale = context.scaleOf(mark, Dim.style);
    final first = context.dataManager.markDatums(mark).first;
    expect(context.legendManager.legends.last.style.fillColor, _green);
    source.setAt(2, 2);
    await context.dataManager.flushNow();
    expect(context.scaleOf(mark, Dim.style), same(scale));
    expect(context.dataManager.markDatums(mark).first, same(first));
    expect(context.dataManager.markDatums(mark).last.style!.fillColor, _blue);
    expect(context.legendManager.legends.last.style.fillColor, _blue);
  });

  testWidgets('时间样本可映射到分位颜色，序数日期仍保留原对象', (tester) async {
    final mark = _point(
      constData([1, 2, 3]),
      extra: [
        Encoder.of(
          dim: Dim.style,
          accessor: (v, _) => DateTime.utc(2024, 1, v),
          scale: const ScaleSpec(type: ScaleType.quantile, ranges: [_red, _green]),
        ),
        Encoder.of(dim: Dim.group, accessor: (v, _) => DateTime.utc(2024, 1, v)),
      ],
    );
    final context = await _pump(tester, [mark]);
    final rows = context.dataManager.markDatums(mark);
    expect(rows.first.style?.fillColor, _red);
    expect(rows.last.style?.fillColor, _green);
    expect(rows.elementAt(1).group?.key, DateTime.utc(2024, 1, 2));
  });

  testWidgets('带颜色前缀的分类名和非有限数值不会中断属性填充', (tester) async {
    final mark = _point(
      constData([1, 2, 3]),
      extra: [
        Encoder.of(dim: Dim.style, accessor: (_, i) => ['#1', 'rgb(1)', '#1'][i]),
        Encoder.of(dim: Dim.opacity, accessor: (_, i) => i == 1 ? double.nan : 0.5),
        Encoder.of(dim: Dim.enterDelay, accessor: (_, i) => i == 1 ? double.infinity : 100),
      ],
    );
    final context = await _pump(tester, [mark]);
    final rows = context.dataManager.markDatums(mark);
    expect(rows.first.style, isNotNull);
    expect(rows.last.style, same(rows.first.style));
    expect(rows.elementAt(1).opacity, isNull);
    expect(rows.elementAt(1).enterDelay, isNull);
    expect(rows.last.opacity, 0.5);
  });

  testWidgets('异步后置变换处理局部输入时不会用单行覆盖整帧', (tester) async {
    final mark = PointMark<int>(
      dataProvider: constData([1, 2, 3]),
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (v, _) => v),
        Encoder.of(dim: Dim.y, accessor: (v, _) => v),
      ],
      transforms: const [_AsyncTransform()],
      animation: null,
    );
    final context = await _pump(tester, [mark]);
    final frame = context.dataManager.markDataMap[mark]!;
    final frames = {mark: frame};
    final changed = await context.dataManager.scalePipeline.applyTransformsPost(
      context,
      [mark],
      frames,
      patches: {
        mark: [frame.datumList[1]],
      },
    );
    expect(changed, isEmpty);
    expect(frames[mark], same(frame));
    expect(frame.datumList, hasLength(3));
  });
}

final class _LocalPoint extends PointMark<int> {
  _LocalPoint(DataProvider<int> source)
    : super(
        dataProvider: source,
        animation: null,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (_, i) => i),
          Encoder.of(dim: Dim.y, accessor: (_, i) => i),
          Encoder.of(dim: Dim.series, accessor: (_, i) => 'S$i'),
          Encoder.of(
            dim: Dim.style,
            accessor: (v, _) => 'C$v',
            scale: const ScaleSpec(ranges: [_green, _blue]),
          ),
        ],
      );

  @override
  List<MarkTransform> postInferenceTransform() => const [];
}

final class _AsyncTransform extends MarkTransform {
  const _AsyncTransform();

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  Future<List<Datum>> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) async => input;
}

const _red = fw.Color(0xffff0000);
const _green = fw.Color(0xff00ff00);
const _blue = fw.Color(0xff0000ff);

PointMark<int> _point(DataProvider<int> source, {ScaleSpec? xScale, List<Encoder<int>> extra = const []}) {
  return PointMark<int>(
    dataProvider: source,
    animation: null,
    encoders: [
      Encoder.of(dim: Dim.x, accessor: (v, _) => v, scale: xScale),
      Encoder.of(dim: Dim.y, accessor: (_, i) => i),
      ...extra,
    ],
  );
}

Future<Context> _pump(WidgetTester tester, List<Mark> marks) async {
  final controller = ChartController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: Chart(
        ChartOption(marks: marks, interactions: const []),
        controller: controller,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!;
}
