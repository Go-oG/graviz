import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _TestContext extends Fake implements Context {
  @override
  void dispose() {}
}

void main() {
  group('Formatter 修复验证', () {
    test('NumberFormatter 科学计数法 0/1000/进位/负零/越界位数与负数货币前缀均正确', () {
      const formatter = NumberFormatter();
      expect(formatter.format(0, const FormatHint(pattern: '.2e')), '0e0');
      expect(formatter.format(1000, const FormatHint(pattern: '.2e')), '1e3');
      expect(formatter.format(9.999e-4, const FormatHint(pattern: '.2e')), '1e-3');
      expect(formatter.format(-0.1, const FormatHint(fractionDigits: 0)), '0');
      expect(formatter.format(1.25, const FormatHint(fractionDigits: 99)), '1.25');
      expect(formatter.format(1.23, const FormatHint(fractionDigits: -5)), '1');
      expect(formatter.format(-1234.5, const FormatHint(pattern: r'$,.2f')), r'-$1,234.5');
      expect(formatter.format(1e25, const FormatHint(fractionDigits: 0)), isNot(contains(',')));
    });

    test('MoneyFormatter 极小值不输出科学计数法、无负零且正确处理 NaN/Infinity', () {
      const money = MoneyFormatter();
      expect(money.format(0.0005), '¥0');
      expect(money.format(-0.004), '¥0');
      expect(money.format(double.nan), 'NaN');
      expect(money.format(double.negativeInfinity), '-¥Infinity');
      expect(money.format(99999999.9), '¥1亿');
      expect(money.format(-12500), '-¥1.25万');
    });

    test('TimeFormatter 单趟分词支持转义字面量且内置时间单位输出准确', () {
      const time = TimeFormatter();
      final dt = DateTime(2026, 3, 5, 9, 4, 7, 8);
      expect(time.format(dt, const FormatHint(timeUnit: TimeUnit.year)), '2026');
      expect(time.format(dt, const FormatHint(timeUnit: TimeUnit.month)), '2026-03');
      expect(time.format(dt, const FormatHint(timeUnit: TimeUnit.millisecond)), '07.008');
      expect(time.format(dt, const FormatHint(pattern: "yyyy-MM-dd 'days' HH:mm")), '2026-03-05 days 09:04');
    });
  });

  group('Composition 修复验证', () {
    test('SpaceFlex 与 SpaceLayer 应用 padding，SpaceLayer.offset 独立平移不压缩 match 子项', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final a = ViewNode(ctx);
      final b = ViewNode(ctx);
      final flex = SpaceFlex(
        padding: const EdgeInsets.fromLTRB(10, 20, 10, 20),
        gap: 10,
        children: [
          FlexItem(composition: CoordComposition('a'), ratio: 1),
          FlexItem(composition: CoordComposition('b'), ratio: 1),
        ],
      ).buildCompositionTree(ctx, {'a': a, 'b': b});

      flex.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(230), const MeasureSpec.exactly(140));
      flex.layout(LayoutReason.firstLayout, 0, 0, 230, 140);
      expect(a.bounds, const Rect.fromLTWH(10, 20, 100, 100));
      expect(b.bounds, const Rect.fromLTWH(120, 20, 100, 100));

      final c = ViewNode(ctx);
      final layer = SpaceLayer(
        padding: const EdgeInsets.all(10),
        children: [
          LayerItem(
            child: CoordComposition('c'),
            width: const SizeParams.match(),
            height: const SizeParams.match(),
            offset: const Offset(15, -5),
          ),
        ],
      ).buildCompositionTree(ctx, {'c': c});

      layer.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      layer.layout(LayoutReason.firstLayout, 0, 0, 200, 100);
      // 扣除 padding(10) 后尺寸保持 180x80，再叠加 offset(15, -5)
      expect(c.size, const Size(180, 80));
      expect(c.left, 25);
      expect(c.top, 5);

      flex.dispose();
      layer.dispose();
    });

    test('CompositionInfo 支持嵌套 FacetRect、去重 coord 并单趟分桶切片', () async {
      final data = [
        {'g': 'A', 'x': 1, 'y': 10},
        {'g': 'B', 'x': 2, 'y': 20},
        {'g': 'A', 'x': 3, 'y': 30},
      ];
      final mainCoord = Cartesian(id: 'c1');
      final sideCoord = Cartesian(id: 'side');
      final mark = PointMark<Map<String, Object?>>(
        id: 'm1',
        coordId: 'c1',
        dataProvider: ConstDataProvider(data),
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (d, _) => d['x']),
          Encoder.of(dim: Dim.y, accessor: (d, _) => d['y']),
        ],
      );
      final option = ChartOption(
        marks: [mark],
        coord: [mainCoord, sideCoord],
        composition: SpaceFlex(
          children: [
            FlexItem(
              composition: FacetRect(
                fieldX: const CompositionField('g'),
                coord: const ['c1', 'c1'], // 故意传入重复 ID 验证去重
              ),
            ),
            FlexItem(composition: CoordComposition('side')),
          ],
        ),
      );
      final info = CompositionInfo.from(option);
      addTearDown(info.dispose);

      // 应有 2 个分面 coord + 1 个 side coord
      expect(info.coords, hasLength(3));
      expect(info.marks, hasLength(2));
      for (final m in info.marks) {
        await m.dataProvider.init();
      }
      expect(info.marks[0].dataProvider.value, hasLength(2));
      expect(info.marks[1].dataProvider.value, hasLength(1));
    });
  });
}
