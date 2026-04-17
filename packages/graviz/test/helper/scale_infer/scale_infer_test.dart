import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  group('InferUtil', () {
    test('normalizeNumber 在 start0 为 true 时正确处理单负值、全负值和非有限数', () {
      final singleNeg = InferUtil.normalizeNumber([-10.0], start0: true);
      expect(singleNeg.start, -10.0);
      expect(singleNeg.end, 0.0);

      final allNeg = InferUtil.normalizeNumber([-10.0, -5.0], start0: true);
      expect(allNeg.start, -10.0);
      expect(allNeg.end, 0.0);

      final withNonFinite = InferUtil.normalizeNumber([double.nan, 2.0, double.infinity, 8.0], start0: false);
      expect(withNonFinite.start, 2.0);
      expect(withNonFinite.end, 8.0);

      expect(() => InferUtil.normalizeNumber([double.nan, double.infinity], start0: false), throwsArgumentError);
    });

    test('adjustStops 拒绝 NaN、Infinity 和非单调停靠点', () {
      expect(() => InferUtil.adjustStops([0.0, double.nan, 1.0], 3), throwsArgumentError);
      expect(() => InferUtil.adjustStops([0.0, double.infinity, 1.0], 3), throwsArgumentError);
      expect(() => InferUtil.adjustStops([0.0, 0.6, 0.4, 1.0], 4), throwsArgumentError);
      expect(InferUtil.adjustStops([0.0, 0.25, 1.0], 3), orderedEquals([0.0, 0.25, 1.0]));
    });

    test('tryToContinuousValues 拒绝数字字符串并跳过非有限数', () {
      expect(InferUtil.tryToContinuousValues(['10', '20'], DataType.number), isNull);
      expect(InferUtil.tryToContinuousValues([1, 2, '3'], DataType.number), isNull);
      expect(
        InferUtil.tryToContinuousValues([1, double.nan, 5, double.infinity], DataType.number),
        orderedEquals([1.0, 5.0]),
      );
    });

    test('normalizeTimeValues 在对齐 TimeUnit 后保证非零跨度', () {
      final sameDay = InferUtil.normalizeTimeValues(
        [DateTime(2024, 3, 1, 8, 0), DateTime(2024, 3, 1, 20, 0)],
        const ScaleSpec(timeUnit: TimeUnit.day),
      );
      expect(sameDay.start, DateTime(2024, 3, 1));
      expect(sameDay.end, DateTime(2024, 3, 2));

      final subMs = InferUtil.normalizeTimeValues(
        [DateTime(2024, 3, 1, 0, 0, 0, 0, 100), DateTime(2024, 3, 1, 0, 0, 0, 0, 600)],
        const ScaleSpec(),
      );
      expect(subMs.end.isAfter(subMs.start), isTrue);
    });

    test('inferDataType 平票时选择参与平票类型中最早出现者', () {
      final result = InferUtil.inferDataType([Object(), 1, 'a', 2, 'b']);
      expect(result, DataType.number);
    });

    test('fitDiscreteRanges 处理空 range 和零数量', () {
      expect(InferUtil.fitDiscreteRanges(0, [1, 2]), isEmpty);
      expect(() => InferUtil.fitDiscreteRanges(2, <int>[]), throwsArgumentError);
      expect(InferUtil.fitDiscreteRanges(2, [1, 2, 3]), orderedEquals([1, 2]));
      expect(InferUtil.fitDiscreteRanges(4, [1, 2]), orderedEquals([1, 2, 1, 2]));
    });
  });

  group('ColorScaleInfer', () {
    final context = _FakeContext();

    test('连续 ColorScale 默认按用户 ranges 做 RGB 插值而非强制 YlGnBu', () {
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);
      final scale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 10],
        ranges: const [red, blue],
        spec: const ScaleSpec(),
      );

      expect(scale, isA<ColorScale>());
      expect(scale.map(0), red);
      expect(scale.map(10), blue);
      expect(scale.map(5), Color.lerp(red, blue, 0.5));
    });

    test('连续 PaintStyle 默认在给定样式颜色之间插值而非替换为 YlGnBu', () {
      const red = Color(0xFFFF0000);
      const green = Color(0xFF00FF00);
      final scale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.style,
        domains: [0, 10],
        ranges: const [
          PaintStyle.fill(fillColor: red),
          PaintStyle.fill(fillColor: green),
        ],
        spec: const ScaleSpec(),
      );

      expect(scale, isA<InterpolatedScale<PaintStyle>>());
      final mid = scale.map(5) as PaintStyle;
      expect(mid.fillColor, Color.lerp(red, green, 0.5));
    });

    test('stops 搭配 PaletteInterpolator 单调递增且处理末尾重复停靠点', () {
      const c0 = Color(0xFFFF0000);
      const c1 = Color(0xFF00FF00);
      const c2 = Color(0xFF0000FF);

      final paletteScale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 10],
        ranges: const [c0, c1, c2],
        spec: ScaleSpec(
          colorInterpolator: Palette.viridis(),
          stops: const [0.0, 0.2, 1.0],
        ),
      );
      expect(paletteScale.map(0), Palette.interpolateViridis(0.0));
      expect(paletteScale.map(2), Palette.interpolateViridis(0.5));
      expect(paletteScale.map(10), Palette.interpolateViridis(1.0));

      final dupEndStopScale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 10],
        ranges: const [c0, c1, c2],
        spec: const ScaleSpec(stops: [0.0, 1.0, 1.0]),
      );
      expect(dupEndStopScale.map(10), c2);
    });

    test('ColorScaleInfer 支持显式 ScaleType 与逆序 domain', () {
      const c0 = Color(0xFFFF0000);
      const c1 = Color(0xFF00FF00);
      const c2 = Color(0xFF0000FF);

      final ordinalScale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [2020, 2021, 2022],
        ranges: const [c0, c1, c2],
        spec: const ScaleSpec(type: ScaleType.ordinal),
      );
      expect(ordinalScale, isA<OrdinalScale<Object, Color>>());
      expect(ordinalScale.map(2020), c0);
      expect(ordinalScale.map(2021), c1);

      final thresholdScale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [50, 10],
        ranges: const [c0, c1, c2],
        spec: const ScaleSpec(type: ScaleType.threshold),
      );
      expect(thresholdScale, isA<ThresholdScale<Color>>());
      expect(thresholdScale.map(5), c0);
      expect(thresholdScale.map(20), c1);
      expect(thresholdScale.map(80), c2);

      final constantScale = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 100],
        ranges: const [c0, c1],
        spec: const ScaleSpec(type: ScaleType.constant),
      );
      expect(constantScale.map(50), c0);

      final reversedRgb = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 10],
        ranges: const [c0, c2],
        spec: const ScaleSpec(sortDomain: true, reverseDomain: true),
      );
      expect(reversedRgb.map(0), c2);
      expect(reversedRgb.map(10), c0);

      final reversedPalette = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [0, 10],
        ranges: const [c0, c1, c2],
        spec: ScaleSpec(
          colorInterpolator: Palette.viridis(),
          stops: const [0.0, 0.25, 1.0],
          sortDomain: true,
          reverseDomain: true,
        ),
      );
      expect(reversedPalette.map(0), Palette.interpolateViridis(1.0));
      expect(reversedPalette.map(7.5), Palette.interpolateViridis(0.5));
      expect(reversedPalette.map(10), Palette.interpolateViridis(0.0));
    });

    test('ColorScaleInfer 在 spec.domains 覆盖类型或混合数据时保留用户 ranges', () {
      const c0 = Color(0xFFFF0000);
      const c1 = Color(0xFF0000FF);

      final overridden = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [1, 2],
        ranges: const [c0, c1],
        spec: const ScaleSpec(domains: ['low', 'high']),
      );
      expect(overridden, isA<OrdinalScale<Object, Color>>());
      expect(overridden.map('low'), c0);
      expect(overridden.map('high'), c1);

      final mixed = ColorScaleInfer().inferScale(
        context,
        dataType: DataType.number,
        dim: Dim.color,
        domains: [1, 2, 'N/A'],
        ranges: const [c0, c1],
        spec: const ScaleSpec(),
      );
      expect(mixed, isA<OrdinalScale<Object, Color>>());
      expect(mixed.map(1), c0);
      expect(mixed.map(2), c1);
    });
  });

  group('PositionScaleInfer', () {
    final context = _FakeContext();
    final intervalMark = _FakeMark(MarkType.interval);
    final lineMark = _FakeMark(MarkType.line);

    test('ScaleType.point 构建 PointScale 并保留 outerPadding', () {
      final domains = UniqueList<Object>()..addAll(['A', 'B', 'C']);
      final scale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.x,
        domains,
        const ScaleSpec(type: ScaleType.point, outerPadding: 0.2),
      );
      expect(scale, isA<PointScale>());
      expect((scale as PointScale).getPaddingOuter(), 0.2);
      expect(scale.range, orderedEquals([0.0, 1.0]));
    });

    test('对数尺度非法 base 与非有限数值不崩溃且不反转区间', () {
      final domains = UniqueList<Object>()..addAll([double.nan, 10, double.infinity]);
      final logScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        domains,
        const ScaleSpec(type: ScaleType.log, base: 0.5, nice: true),
      );
      expect(logScale, isA<LogScale>());
      expect((logScale as LogScale).base, 10.0);
      expect(logScale.domain.first < logScale.domain.last, isTrue);

      final linearScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        UniqueList<Object>()..addAll([double.nan, 2, 8, double.infinity]),
        const ScaleSpec(nice: true),
      );
      expect(linearScale, isA<LinearScale>());
      expect(linearScale.domain.first <= 2, isTrue);
      expect(linearScale.domain.last >= 8, isTrue);
    });

    test('全负值 start0=true nice=false 包含 0，极小单值不按 0 扩展到 10', () {
      final negScale = PositionScaleInfer.inferScale(
        context,
        intervalMark,
        Dim.y,
        UniqueList<Object>()..addAll([-10, -2]),
        const ScaleSpec(start0: true, nice: false),
      );
      expect(negScale, isA<LinearScale>());
      expect(negScale.domain, orderedEquals([-10.0, 0.0]));

      final tinyScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        UniqueList<Object>()..addAll([1e-10]),
        const ScaleSpec(start0: false, nice: false),
      );
      expect(tinyScale.domain.first, closeTo(0.5e-10, 1e-16));
      expect(tinyScale.domain.last, closeTo(1.5e-10, 1e-16));
    });

    test('回退 BandScale 不双重叠加 outerPadding，Constant 与 Diverging 保留用户配置', () {
      final otherDomains = UniqueList<Object>()..addAll([_DummyCategory.a, _DummyCategory.b]);
      final bandFromOther = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.x,
        otherDomains,
        const ScaleSpec(outerPadding: 0.2),
      );
      expect(bandFromOther, isA<BandScale>());
      expect(bandFromOther.range, orderedEquals([0.0, 1.0]));
      expect((bandFromOther as BandScale).paddingOuter, 0.2);

      final fallbackBand = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.x,
        UniqueList<Object>()..addAll(['A', 'B']),
        const ScaleSpec(type: ScaleType.time, outerPadding: 0.2),
      );
      expect(fallbackBand, isA<BandScale>());
      expect(fallbackBand.range, orderedEquals([0.0, 1.0]));

      final constantScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        UniqueList<Object>()..addAll([0, 10]),
        const ScaleSpec(type: ScaleType.constant, ranges: [0.5], nice: false),
      );
      expect(constantScale, isA<ConstantScale>());
      expect(constantScale.map(3), 0.5);

      final divergingScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        UniqueList<Object>()..addAll([-10, 100]),
        const ScaleSpec(type: ScaleType.diverging, domains: [-10, 0, 100], nice: false),
      );
      expect(divergingScale, isA<DivergingScale>());
      expect(divergingScale.domain, orderedEquals([-10.0, 0.0, 100.0]));
      expect(divergingScale.map(0), closeTo(0.5, 1e-9));

      final invalidIntervalScale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.y,
        UniqueList<Object>()..addAll([0, 10]),
        const ScaleSpec(interval: -5, minInterval: double.nan, nice: true),
      );
      expect(invalidIntervalScale, isA<LinearScale>());
    });

    test('TimeScale 在同日 TimeUnit.day 下不坍缩为零跨度', () {
      final domains = UniqueList<Object>()
        ..addAll([DateTime(2024, 5, 1, 6, 0), DateTime(2024, 5, 1, 18, 0)]);
      final scale = PositionScaleInfer.inferScale(
        context,
        lineMark,
        Dim.x,
        domains,
        const ScaleSpec(timeUnit: TimeUnit.day),
      );
      expect(scale, isA<TimeScale>());
      final ts = scale as TimeScale;
      expect(ts.endTime.isAfter(ts.startTime), isTrue);
      expect(ts.map(DateTime(2024, 5, 1, 6, 0)), closeTo(0.25, 1e-9));
      expect(ts.map(DateTime(2024, 5, 1, 18, 0)), closeTo(0.75, 1e-9));
    });
  });

  group('ScaleInfer', () {
    final context = _FakeContext();
    final mark = _FakeMark(MarkType.point);

    test('ScaleType.identity 构建 Identity，单 range 与 constant 映射到未知值也返回常量', () {
      final identityScale = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([2.0, 8.0]),
        ranges: const [1.0],
        spec: const ScaleSpec(type: ScaleType.identity),
      );
      expect(identityScale, isA<Identity>());
      expect(identityScale.map(5.0), 5.0);

      final singleRangeScale = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.opacity,
        domains: UniqueList<Object>()..addAll([0, 100]),
        ranges: const [0.8],
        spec: const ScaleSpec(domains: [0, 100]),
      );
      expect(singleRangeScale, isA<OrdinalScale<Object, double>>());
      expect(singleRangeScale.range.length, 1);
      expect(singleRangeScale.map(50), 0.8);
    });

    test('非正值 log 回退、quantile 保留频次且拒绝数字字符串、threshold 自动排序', () {
      final nonPosLog = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([0, 10]),
        ranges: const [2.0, 20.0],
        spec: const ScaleSpec(type: ScaleType.log),
      );
      expect(nonPosLog, isA<InterpolatedScale<double>>());
      expect(nonPosLog.scaleType, ScaleType.linear);
      expect(nonPosLog.map(5), closeTo(11.0, 1e-9));

      final strQuantile = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.string,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll(['10', '20', '30']),
        ranges: const [2.0, 10.0],
        spec: const ScaleSpec(type: ScaleType.quantile),
      );
      expect(strQuantile, isA<OrdinalScale<Object, double>>());
      expect(strQuantile.map('10'), 2.0);

      final dupQuantile = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([1, 10]),
        ranges: const [1.0, 2.0],
        spec: const ScaleSpec(type: ScaleType.quantile, domains: [1, 1, 1, 1, 10]),
      );
      expect(dupQuantile, isA<QuantileScale<double>>());
      expect(dupQuantile.domain.length, 5);

      final unsortedThreshold = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([50, 10]),
        ranges: const [1.0, 2.0, 3.0],
        spec: const ScaleSpec(type: ScaleType.threshold, sortDomain: false),
      );
      expect(unsortedThreshold, isA<ThresholdScale<double>>());
      expect(unsortedThreshold.map(5), 1.0);
      expect(unsortedThreshold.map(20), 2.0);
      expect(unsortedThreshold.map(60), 3.0);
    });

    test('支持 VM 下 int ranges 转 double、不可插值 V 安全回退、PointScale 保留 outerPadding', () {
      final intRanges = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([0, 10]),
        ranges: const [1.0, 2.0],
        spec: const ScaleSpec(ranges: [0, 10]),
      );
      expect(intRanges.map(5), closeTo(5.0, 1e-9));

      final nonLerp = ScaleInfer<String>().inferScale(
        context,
        dataType: DataType.number,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll([0, 10]),
        ranges: const ['small', 'large'],
        spec: const ScaleSpec(type: ScaleType.linear),
      );
      expect(nonLerp, isA<OrdinalScale<Object, String>>());
      expect(nonLerp.map(0), 'small');
      expect(nonLerp.map(10), 'large');

      final pointScale = ScaleInfer<double>().inferScale(
        context,
        dataType: DataType.string,
        mark: mark,
        dim: Dim.width,
        domains: UniqueList<Object>()..addAll(['A', 'B']),
        ranges: const [0.0, 100.0],
        spec: const ScaleSpec(type: ScaleType.point, outerPadding: 0.3),
      );
      expect(pointScale, isA<PointScale<Object>>());
      expect((pointScale as PointScale<Object>).getPaddingOuter(), 0.3);
    });
  });
}

enum _DummyCategory { a, b }

final class _FakeContext extends Fake implements Context {
  @override
  final ChartOption option = ChartOption(marks: const []);
}

final class _FakeMark extends Fake implements Mark {
  @override
  final MarkType markType;

  @override
  final String? coordId = null;

  _FakeMark(this.markType);
}
