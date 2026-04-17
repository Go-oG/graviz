import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' as g;

void main() {
  test('double 和 num 动画均保留小数进度且显式整数动画仍取整', () {
    expect(g.DynamicTween<double>(0.0, 1.0).transform(0.25), closeTo(0.25, 1e-9));
    expect(g.DynamicTween<num>(0.0, 1).transform(0.25), closeTo(0.25, 1e-9));
    expect(g.DynamicTween<int>(0, 10).transform(0.25), 3);
  });

  for (final ranges in [
    <double>[0, 1],
    <double>[0, 1, 2],
  ]) {
    testWidgets('${ranges.length} 个范围值的数值视觉尺度保留小数', (tester) async {
      final encoder = g.Encoder<double>.of(
        dim: g.Dim.width,
        accessor: (value, _) => value,
        scale: g.ScaleSpec(type: g.ScaleType.linear, ranges: ranges, nice: false),
      );
      final mark = g.PointMark<double>(
        encoders: [
          g.Encoder.of(dim: g.Dim.x, accessor: (value, _) => value),
          g.Encoder.of(dim: g.Dim.y, accessor: (value, _) => value),
          encoder,
        ],
        dataProvider: g.constData<double>([0, 2.5, 5, 7.5, 10]),
        animation: g.AnimationSpec.none,
      );
      final controller = g.ChartController();
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(
            width: 400,
            height: 300,
            child: g.Chart(g.ChartOption(marks: [mark]), controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scale = controller.context!.scaleManager.get(mark, encoder)!;
      expect(scale.map(2.5), closeTo(ranges.last * 0.25, 1e-9));
      expect(scale.map(7.5), closeTo(ranges.last * 0.75, 1e-9));
      final numericScale = g.ScaleInfer<num>().inferScale(
        controller.context!,
        dataType: g.DataType.number,
        mark: mark,
        dim: g.Dim.width,
        domains: g.UniqueList<Object>()..addAll([0, 10]),
        ranges: ranges,
      );
      expect(numericScale.map(2.5), closeTo(ranges.last * 0.25, 1e-9));
      await tester.pumpWidget(const fw.SizedBox.shrink());
      controller.dispose();
    });
  }

  test('虚线路径动画保留每一段长度的小数中间值', () {
    const animation = g.PathInAnimation();
    const spec = g.AnimData(animation: animation);
    final shape = g.LineShape(fw.Offset.zero, const fw.Offset(100, 0), dash: const [1, 3]);
    final frame = animation.createAnimaFrame(false, spec, g.EmptyShape(), shape);
    animation.applyAnim(frame, 0.25);
    expect(shape.dash, orderedEquals([1.75, 5.25]));
    animation.applyAnim(frame, 1);
    expect(shape.dash, orderedEquals([1.0, 3.0]));
    shape.dispose();
  });

  test('标记分组将数值相等的整数和浮点数放入同一组', () {
    expect(g.GroupUtil.groupKey([1]), g.GroupUtil.groupKey([1.0]));
    expect(g.GroupUtil.groupKey([0]), g.GroupUtil.groupKey([-0.0]));
    expect(g.GroupUtil.groupKey([1]), isNot(g.GroupUtil.groupKey(['1'])));
    expect(g.GroupUtil.groupKey([1.00000001]), isNot(g.GroupUtil.groupKey([1.00000002])));
  });

  test('数据变换按相等数值分组并保留字符串分组', () {
    final groups = g.DTransformUtil.groupRows(
      [
        {'key': 1},
        {'key': 1.0},
        {'key': '1'},
      ],
      ['key'],
    );
    expect(groups.values.map((rows) => rows.length), unorderedEquals([2, 1]));
  });

  test('DataRow 将整数转换成浮点数', () {
    final row = g.DataRow(index: 0)..set('value', 2);
    expect(row.getAs<double>('value'), 2.0);
    expect(() => row.getAs<String>('value'), throwsArgumentError);
  });

  test('DataRow 将浮点数转换成整数', () {
    final row = g.DataRow(index: 0)..set('value', 2.75);
    expect(row.getAs<int>('value'), 2);
  });

  test('Tooltip 按数值排序时兼容混合整数和浮点数', () {
    final items = <g.TooltipItem>[_TooltipItem(10.0), _TooltipItem(2)];
    g.TooltipOrder.valueAsc.sort(items);
    expect(items.map((item) => item.getOrderValue()), orderedEquals([2, 10]));
    g.TooltipOrder.valueDesc.sort(items);
    expect(items.map((item) => item.getOrderValue()), orderedEquals([10, 2]));
  });

  test('JSON 和 CSV 超过后台解析阈值后仍返回完整数据', () async {
    final manager = g.IsolateManager();
    addTearDown(manager.dispose);
    final json = g.JsonDataProvider('[{"value":1}]', isolateThreshold: 0, isolateManager: manager);
    final csv = g.CSVDataProvider('value\n1\n', isolateThreshold: 0, isolateManager: manager);
    addTearDown(json.dispose);
    addTearDown(csv.dispose);
    expect(await json.onBuildDataTable(), [
      {'value': 1},
    ]);
    expect(await csv.onBuildDataTable(), [
      {'value': 1},
    ]);
  });
}

class _TooltipItem implements g.TooltipItem {
  @override
  final num value;

  _TooltipItem(this.value);

  @override
  Comparable getOrderValue() => value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
