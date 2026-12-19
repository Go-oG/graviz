import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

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

TooltipMenu? _captureMenu(
  Context context,
  TooltipInteraction interaction,
  Offset position,
) {
  TooltipMenu? captured;
  final handler = _TooltipMenuSpy((menu) => captured = menu);
  final disposer = context.actionDispatcher.addHandler(handler);
  try {
    interaction.onHoverUpdate(
      context,
      GestureEvent(type: GestureType.hoverMove, rawEvent: PointerHoverEvent(position: position)),
    );
    return captured;
  } finally {
    disposer.dispose();
  }
}

final class _TooltipMenuSpy extends ActionHandler {
  final void Function(TooltipMenu? menu) onMenu;

  _TooltipMenuSpy(this.onMenu);

  @override
  int get priority => Priority.highest.value;

  @override
  List<Type> get supportActionType => const [TooltipAction];

  @override
  HandleResult handleAction(Context c, ChartAction action) {
    if (action is TooltipAction) {
      onMenu(action.menu);
    }
    return HandleResult.continuance;
  }
}

void main() {
  group('AntV G2 Tooltip title 与 Item 生成规则', () {
    testWidgets('单系列柱状图：title 取 X 值，item 名称取 Y 字段名，样式使用 itemTitleStyle', (tester) async {
      const titleStyle = fw.TextStyle(fontSize: 18, fontWeight: fw.FontWeight.bold);
      const itemTitleStyle = fw.TextStyle(fontSize: 12);
      const itemDescStyle = fw.TextStyle(fontSize: 13);
      final mark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'genre', accessor: (row, _) => row['genre']),
          Encoder.of(dim: Dim.y, fieldName: 'sold', accessor: (row, _) => row['sold']),
        ],
        dataProvider: ConstDataProvider([
          {'genre': 'Sports', 'sold': 275},
          {'genre': 'Strategy', 'sold': 115},
        ]),
        animation: null,
      );
      final interaction = TooltipInteraction(
        shared: true,
        wait: Duration.zero,
        toolTip: const Tooltip(
          titleStyle: titleStyle,
          itemTitleStyle: itemTitleStyle,
          itemDescStyle: itemDescStyle,
        ),
      );
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final view = context.viewManager.markViewMap[mark]!;
      final target = view
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Sports');
      final pos = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);

      final menu = _captureMenu(context, interaction, pos)!;
      expect(menu.title, 'Sports');
      expect(menu.titleStyle, titleStyle);
      expect(menu.itemList, hasLength(1));
      expect(menu.itemList.single.title, 'sold');
      expect(menu.itemList.single.desc, '275');
      expect(menu.itemList.single.titleStyle, itemTitleStyle);
      expect(menu.itemList.single.descStyle, itemDescStyle);

      await _disposeChart(tester, controller);
    });

    testWidgets('颜色通道与 X 相同（单系列彩色柱图）不重复主标题，item 名称回退到 Y 字段名', (tester) async {
      final mark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'genre', accessor: (row, _) => row['genre']),
          Encoder.of(dim: Dim.y, fieldName: 'sold', accessor: (row, _) => row['sold']),
          Encoder.of(dim: Dim.style, fieldName: 'genre', accessor: (row, _) => row['genre']),
        ],
        dataProvider: ConstDataProvider([
          {'genre': 'Sports', 'sold': 275},
          {'genre': 'Strategy', 'sold': 115},
        ]),
        animation: null,
      );
      final interaction = TooltipInteraction(shared: true, wait: Duration.zero);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final view = context.viewManager.markViewMap[mark]!;
      final target = view
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Sports');
      final pos = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);

      final menu = _captureMenu(context, interaction, pos)!;
      expect(menu.title, 'Sports');
      expect(menu.itemList, hasLength(1));
      expect(menu.itemList.single.title, 'sold');
      expect(menu.itemList.single.desc, '275');

      await _disposeChart(tester, controller);
    });

    testWidgets('多系列支持 groupName 开关，且相同数值的不同系列不会被误去重', (tester) async {
      Mark<Map<String, Object>> buildMark() => PointMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'month', accessor: (row, _) => row['month']),
          Encoder.of(dim: Dim.y, fieldName: 'sales', accessor: (row, _) => row['sales']),
          Encoder.of(dim: Dim.style, fieldName: 'city', accessor: (row, _) => row['city']),
        ],
        dataProvider: ConstDataProvider([
          {'month': 'Jan', 'sales': 100, 'city': 'Beijing'},
          {'month': 'Jan', 'sales': 100, 'city': 'Shanghai'},
          {'month': 'Feb', 'sales': 80, 'city': 'Beijing'},
        ]),
        animation: null,
      );

      for (final (useGroupName, expectedNames) in [
        (true, ['Beijing', 'Shanghai']),
        (false, ['sales', 'sales']),
      ]) {
        final mark = buildMark();
        final interaction = TooltipInteraction(shared: true, groupName: useGroupName, wait: Duration.zero);
        final controller = ChartController();
        await _pumpChart(
          tester,
          controller,
          ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
        );

        final context = controller.context!;
        final view = context.viewManager.markViewMap[mark]!;
        final target = view
            .getAllElements()
            .whereType<LeafElement>()
            .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Jan');
        final pos = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);

        final menu = _captureMenu(context, interaction, pos)!;
        expect(menu.title, 'Jan');
        expect(menu.itemList.map((e) => e.title), unorderedEquals(expectedNames));
        expect(menu.itemList.map((e) => e.desc), ['100', '100']);

        await _disposeChart(tester, controller);
      }
    });

    testWidgets('堆叠柱状图展示每段真实切片值而非累计堆叠值', (tester) async {
      final mark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'month', accessor: (row, _) => row['month']),
          Encoder.of(dim: Dim.y, fieldName: 'sales', accessor: (row, _) => row['sales']),
          Encoder.of(dim: Dim.style, fieldName: 'city', accessor: (row, _) => row['city']),
        ],
        transforms: const [StackMarkTransform()],
        dataProvider: ConstDataProvider([
          {'month': 'Jan', 'sales': 20, 'city': 'Beijing'},
          {'month': 'Jan', 'sales': 30, 'city': 'Shanghai'},
        ]),
        animation: null,
      );
      final interaction = TooltipInteraction(shared: true, wait: Duration.zero);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final view = context.viewManager.markViewMap[mark]!;
      final target = view.getAllElements().whereType<LeafElement>().first;
      final pos = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);

      final menu = _captureMenu(context, interaction, pos)!;
      expect(menu.title, 'Jan');
      expect(
        Map.fromEntries(menu.itemList.map((e) => MapEntry(e.title, e.desc))),
        {'Beijing': '20', 'Shanghai': '30'},
      );

      await _disposeChart(tester, controller);
    });

    testWidgets('多系列折线图（ElementGroup）在 shared 与单点模式下均正确解析当前 X 顶点与实心色点', (tester) async {
      LineMark<Map<String, Object>> buildLine() => LineMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'month', accessor: (row, _) => row['month']),
          Encoder.of(dim: Dim.y, fieldName: 'temp', accessor: (row, _) => row['temp']),
          Encoder.of(dim: Dim.style, fieldName: 'city', accessor: (row, _) => row['city']),
        ],
        dataProvider: ConstDataProvider([
          {'month': 'Jan', 'temp': 10, 'city': 'Beijing'},
          {'month': 'Feb', 'temp': 22, 'city': 'Beijing'},
          {'month': 'Mar', 'temp': 35, 'city': 'Beijing'},
          {'month': 'Jan', 'temp': 15, 'city': 'Shanghai'},
          {'month': 'Feb', 'temp': 28, 'city': 'Shanghai'},
          {'month': 'Mar', 'temp': 40, 'city': 'Shanghai'},
        ]),
        animation: null,
      );

      // 1. shared: true 模式下沿 X 滑动定位到 Feb
      final sharedLine = buildLine();
      final sharedInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final sharedController = ChartController();
      await _pumpChart(
        tester,
        sharedController,
        ChartOption(coord: [Cartesian()], marks: [sharedLine], interactions: [sharedInteraction]),
      );
      final sharedContext = sharedController.context!;
      final sharedView = sharedContext.viewManager.markViewMap[sharedLine]!;
      final febLeaf = sharedView.elementStore
          .markElements()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Feb' && e.datum.rowDimData(Dim.style) == 'Beijing');
      final febAttr = febLeaf.attr! as OffsetLayoutAttr;
      final febGlobal = sharedView.localToGlobal(
        sharedView.convert(febAttr.normalizedX, febAttr.normalizedY),
        includeScroll: true,
      );

      final sharedMenu = _captureMenu(sharedContext, sharedInteraction, febGlobal)!;
      expect(sharedMenu.title, 'Feb');
      expect(
        Map.fromEntries(sharedMenu.itemList.map((e) => MapEntry(e.title, e.desc))),
        {'Beijing': '22', 'Shanghai': '28'},
      );
      expect(sharedMenu.itemList.every((item) => item.style.canDrawArea), isTrue);

      // 同组微移应直接复用 itemList 实例
      final reusedMenu = _captureMenu(sharedContext, sharedInteraction, febGlobal + const Offset(2, 4))!;
      expect(identical(sharedMenu.itemList, reusedMenu.itemList), isTrue);
      expect(reusedMenu.anchor, febGlobal + const Offset(2, 4));
      await _disposeChart(tester, sharedController);

      // 2. shared: false 模式下直接命中折线的 Mar 顶点，不应错误退回首个顶点 Jan
      final singleLine = buildLine();
      final singleInteraction = TooltipInteraction(shared: false, wait: Duration.zero);
      final singleController = ChartController();
      await _pumpChart(
        tester,
        singleController,
        ChartOption(coord: [Cartesian()], marks: [singleLine], interactions: [singleInteraction]),
      );
      final singleContext = singleController.context!;
      final singleView = singleContext.viewManager.markViewMap[singleLine]!;
      final marLeaf = singleView.elementStore
          .markElements()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Mar' && e.datum.rowDimData(Dim.style) == 'Shanghai');
      final marAttr = marLeaf.attr! as OffsetLayoutAttr;
      final marGlobal = singleView.localToGlobal(
        singleView.convert(marAttr.normalizedX, marAttr.normalizedY),
        includeScroll: true,
      );

      final singleMenu = _captureMenu(singleContext, singleInteraction, marGlobal)!;
      expect(singleMenu.title, 'Mar');
      expect(singleMenu.itemList.any((e) => e.title == 'Shanghai' && e.desc == '40'), isTrue);
      await _disposeChart(tester, singleController);
    });

    testWidgets('饼图（无 X 编码或恒定 X）不显示无效标题 0，item 名称取分类颜色值', (tester) async {
      final mark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.valueOf(dim: Dim.x, value: 0),
          Encoder.of(dim: Dim.y, fieldName: 'percent', accessor: (row, _) => row['percent']),
          Encoder.of(dim: Dim.style, fieldName: 'item', accessor: (row, _) => row['item']),
        ],
        transforms: const [StackMarkTransform()],
        dataProvider: ConstDataProvider([
          {'item': 'Alpha', 'percent': 40},
          {'item': 'Beta', 'percent': 60},
        ]),
        animation: null,
      );
      final interaction = TooltipInteraction(shared: false, wait: Duration.zero);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Theta()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final view = context.viewManager.markViewMap[mark]!;
      final target = view
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.style) == 'Beta');
      final pos = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);

      final menu = _captureMenu(context, interaction, pos)!;
      expect(menu.title, isNull);
      expect(menu.itemList, hasLength(1));
      expect(menu.itemList.single.title, 'Beta');
      expect(menu.itemList.single.desc, '60');

      await _disposeChart(tester, controller);
    });

    testWidgets('区间图（y0/y1）、热力图（CellMark）与箱线图（BoxPlot）按 G2 规则生成标题与条目', (tester) async {
      // 1. RangeYMark (y0 ~ y1)
      final rangeMark = RangeYMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'day', accessor: (row, _) => row['day']),
          Encoder.of(dim: Dim.y0, fieldName: 'low', accessor: (row, _) => row['low']),
          Encoder.of(dim: Dim.y1, fieldName: 'high', accessor: (row, _) => row['high']),
        ],
        dataProvider: ConstDataProvider([
          {'day': 'Mon', 'low': 10, 'high': 25},
        ]),
        animation: null,
      );
      final rangeInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final rangeController = ChartController();
      await _pumpChart(
        tester,
        rangeController,
        ChartOption(coord: [Cartesian()], marks: [rangeMark], interactions: [rangeInteraction]),
      );
      final rangeView = rangeController.context!.viewManager.markViewMap[rangeMark]!;
      final rangeLeaf = rangeView.getAllElements().whereType<LeafElement>().first;
      final rangePos = rangeView.localToGlobal(rangeLeaf.boundary.boxCenter, includeScroll: true);
      final rangeMenu = _captureMenu(rangeController.context!, rangeInteraction, rangePos)!;
      expect(rangeMenu.title, 'Mon');
      expect(rangeMenu.itemList.single.title, 'low ~ high');
      expect(rangeMenu.itemList.single.desc, '10 ~ 25');
      await _disposeChart(tester, rangeController);

      // 2. CellMark (Heatmap)
      final cellMark = CellMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'day', accessor: (row, _) => row['day']),
          Encoder.of(dim: Dim.y, fieldName: 'hour', accessor: (row, _) => row['hour']),
          Encoder.of(dim: Dim.style, fieldName: 'count', accessor: (row, _) => row['count']),
        ],
        dataProvider: ConstDataProvider([
          {'day': 'Mon', 'hour': '10:00', 'count': 42},
          {'day': 'Tue', 'hour': '11:00', 'count': 18},
        ]),
        animation: null,
      );
      final cellInteraction = TooltipInteraction(shared: false, wait: Duration.zero);
      final cellController = ChartController();
      await _pumpChart(
        tester,
        cellController,
        ChartOption(coord: [Cartesian()], marks: [cellMark], interactions: [cellInteraction]),
      );
      final cellView = cellController.context!.viewManager.markViewMap[cellMark]!;
      final cellLeaf = cellView
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Mon');
      final cellPos = cellView.localToGlobal(cellLeaf.boundary.boxCenter, includeScroll: true);
      final cellMenu = _captureMenu(cellController.context!, cellInteraction, cellPos)!;
      expect(cellMenu.title, 'Mon');
      expect(cellMenu.itemList.single.title, '10:00');
      expect(cellMenu.itemList.single.desc, '42');
      await _disposeChart(tester, cellController);

      // 3. BoxMark (BoxPlot 展开为 min/q1/median/q3/max)
      final boxMark = BoxMark<Map<String, Object>>(
        boxType: BoxType.boxplot,
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'group', accessor: (row, _) => row['group']),
          Encoder.of(dim: Dim.y, fieldName: 'stats', accessor: (row, _) => row['stats']),
        ],
        dataProvider: ConstDataProvider([
          {
            'group': 'G1',
            'stats': [10, 20, 30, 40, 50],
          },
        ]),
        animation: null,
      );
      final boxInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final boxController = ChartController();
      await _pumpChart(
        tester,
        boxController,
        ChartOption(coord: [Cartesian()], marks: [boxMark], interactions: [boxInteraction]),
      );
      final boxView = boxController.context!.viewManager.markViewMap[boxMark]!;
      final boxLeaf = boxView.getAllElements().whereType<LeafElement>().first;
      final boxPos = boxView.localToGlobal(boxLeaf.boundary.boxCenter, includeScroll: true);
      final boxMenu = _captureMenu(boxController.context!, boxInteraction, boxPos)!;
      expect(boxMenu.title, 'G1');
      expect(boxMenu.itemList.map((e) => e.title), ['min', 'q1', 'median', 'q3', 'max']);
      expect(boxMenu.itemList.map((e) => e.desc), ['10', '20', '30', '40', '50']);
      await _disposeChart(tester, boxController);
    });

    testWidgets('DateTime 按 TimeScale 粒度格式化，且空字符串 title 显式隐藏标题', (tester) async {
      final t1 = DateTime(2026, 3, 15, 14, 30);
      final t2 = DateTime(2026, 3, 15, 15, 45);
      PointMark<Map<String, Object>> buildMark() => PointMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'time',
            scale: const ScaleSpec(timeUnit: TimeUnit.minute),
            accessor: (row, _) => row['time'],
          ),
          Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (row, _) => row['value']),
        ],
        dataProvider: ConstDataProvider([
          {'time': t1, 'value': 12.5},
          {'time': t2, 'value': 18.0},
        ]),
        animation: null,
      );

      final mark = buildMark();
      final interaction = TooltipInteraction(shared: true, wait: Duration.zero);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );
      final view = controller.context!.viewManager.markViewMap[mark]!;
      final firstLeaf = view
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == t1);
      final firstPos = view.localToGlobal(firstLeaf.boundary.boxCenter, includeScroll: true);
      final menu = _captureMenu(controller.context!, interaction, firstPos)!;
      expect(menu.title, '2026-03-15 14:30');
      expect(menu.itemList.single.title, 'value');
      expect(menu.itemList.single.desc, '12.5');
      await _disposeChart(tester, controller);

      // 显式 title: '' 隐藏标题
      final hiddenMark = buildMark();
      final hiddenTitleInteraction = TooltipInteraction(
        shared: true,
        wait: Duration.zero,
        toolTip: const Tooltip(title: ''),
      );
      final hiddenController = ChartController();
      await _pumpChart(
        tester,
        hiddenController,
        ChartOption(coord: [Cartesian()], marks: [hiddenMark], interactions: [hiddenTitleInteraction]),
      );
      final hiddenView = hiddenController.context!.viewManager.markViewMap[hiddenMark]!;
      final leaf = hiddenView.getAllElements().whereType<LeafElement>().first;
      final hiddenMenu = _captureMenu(
        hiddenController.context!,
        hiddenTitleInteraction,
        hiddenView.localToGlobal(leaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(hiddenMenu.title, isNull);
      await _disposeChart(tester, hiddenController);
    });

    testWidgets('显式配置 FieldTooltipItemSpec 与 CallbackTooltipItemSpec 时优先按 spec 解析', (tester) async {
      const itemTitleStyle = fw.TextStyle(fontSize: 12);
      const customStyle = PaintStyle.fill(fillColor: fw.Color(0xFF1677FF));
      IntervalMark<Map<String, Object>> buildMark() => IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'genre', accessor: (row, _) => row['genre']),
          Encoder.of(dim: Dim.y, fieldName: 'sold', accessor: (row, _) => row['sold']),
          Encoder.of(dim: Dim.style, fieldName: 'region', accessor: (row, _) => row['region']),
        ],
        dataProvider: ConstDataProvider([
          {'genre': 'Sports', 'sold': 275, 'region': 'East'},
        ]),
        animation: null,
      );

      // 1. FieldTooltipItemSpec 走 spec.resolve，title 取 titleDim 字段名，样式使用 itemTitleStyle
      final fieldMark = buildMark();
      final fieldInteraction = TooltipInteraction(
        shared: true,
        wait: Duration.zero,
        toolTip: const Tooltip(
          itemTitleStyle: itemTitleStyle,
          item: FieldTooltipItemSpec(
            titleDim: Dim.y,
            valueDim: Dim.y,
            shape: ShapeSpec.rect,
            style: customStyle,
          ),
        ),
      );
      final fieldController = ChartController();
      await _pumpChart(
        tester,
        fieldController,
        ChartOption(coord: [Cartesian()], marks: [fieldMark], interactions: [fieldInteraction]),
      );
      final fieldView = fieldController.context!.viewManager.markViewMap[fieldMark]!;
      final fieldLeaf = fieldView.getAllElements().whereType<LeafElement>().first;
      final fieldMenu = _captureMenu(
        fieldController.context!,
        fieldInteraction,
        fieldView.localToGlobal(fieldLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(fieldMenu.title, 'Sports');
      expect(fieldMenu.itemList, hasLength(1));
      expect(fieldMenu.itemList.single.title, 'sold');
      expect(fieldMenu.itemList.single.desc, '275');
      expect(fieldMenu.itemList.single.shape, ShapeSpec.rect);
      expect(fieldMenu.itemList.single.style, customStyle);
      expect(fieldMenu.itemList.single.titleStyle, itemTitleStyle);
      await _disposeChart(tester, fieldController);

      // 2. CallbackTooltipItemSpec 走自定义映射
      final cbMark = buildMark();
      final cbInteraction = TooltipInteraction(
        shared: true,
        wait: Duration.zero,
        toolTip: Tooltip(
          item: CallbackTooltipItemSpec((context, view, ele, tooltip) {
            return TooltipItem(
              title: 'custom',
              desc: 'val:${(ele as LeafElement).datum.rowDimData(Dim.y)}',
              value: ele.datum.rowDimData(Dim.y),
              style: customStyle,
              markIndex: 0,
              element: ele,
              titleStyle: tooltip.getItemTitleStyle(context),
              descStyle: tooltip.getItemDescStyle(context),
            );
          }),
        ),
      );
      final cbController = ChartController();
      await _pumpChart(
        tester,
        cbController,
        ChartOption(coord: [Cartesian()], marks: [cbMark], interactions: [cbInteraction]),
      );
      final cbView = cbController.context!.viewManager.markViewMap[cbMark]!;
      final cbLeaf = cbView.getAllElements().whereType<LeafElement>().first;
      final cbMenu = _captureMenu(
        cbController.context!,
        cbInteraction,
        cbView.localToGlobal(cbLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(cbMenu.itemList.single.title, 'custom');
      expect(cbMenu.itemList.single.desc, 'val:275');
      await _disposeChart(tester, cbController);
    });

    testWidgets('未配置 TooltipItemSpec 时过滤直接编码的 PaintStyle/Color，且 1D 热力图不显示占位 Y 值 0', (tester) async {
      // 1. style 编码直接返回 PaintStyle 时，item 名称应回退到 Y 字段名而非 PaintStyle.toString()
      final styledMark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'day', accessor: (row, _) => row['day']),
          Encoder.of(dim: Dim.y, fieldName: 'sales', accessor: (row, _) => row['sales']),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => const PaintStyle.fill(fillColor: fw.Color(0xFFE41A1C)),
          ),
        ],
        dataProvider: ConstDataProvider([
          {'day': 'Mon', 'sales': 88},
        ]),
        animation: null,
      );
      final styledInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final styledController = ChartController();
      await _pumpChart(
        tester,
        styledController,
        ChartOption(coord: [Cartesian()], marks: [styledMark], interactions: [styledInteraction]),
      );
      final styledView = styledController.context!.viewManager.markViewMap[styledMark]!;
      final styledLeaf = styledView.getAllElements().whereType<LeafElement>().first;
      final styledMenu = _captureMenu(
        styledController.context!,
        styledInteraction,
        styledView.localToGlobal(styledLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(styledMenu.title, 'Mon');
      expect(styledMenu.itemList.single.title, 'sales');
      expect(styledMenu.itemList.single.desc, '88');
      // LeafElement.buildTooltipItem 在 Tooltip.item == null 时也应安全走自动推断
      final builtItem = styledLeaf.buildTooltipItem(styledView, const Tooltip());
      expect(builtItem?.title, 'sales');
      expect(builtItem?.desc, '88');
      await _disposeChart(tester, styledController);

      // 2. 1D CellMark（恒定 Y 编码）item 名称取颜色度量字段名而非常量 '0'
      final cell1D = CellMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'day', accessor: (row, _) => row['day']),
          Encoder.valueOf(dim: Dim.y, value: 0),
          Encoder.of(dim: Dim.style, fieldName: 'count', accessor: (row, _) => row['count']),
        ],
        dataProvider: ConstDataProvider([
          {'day': 'Mon', 'count': 42},
          {'day': 'Tue', 'count': 18},
        ]),
        animation: null,
      );
      final cellInteraction = TooltipInteraction(shared: false, wait: Duration.zero);
      final cellController = ChartController();
      await _pumpChart(
        tester,
        cellController,
        ChartOption(coord: [Cartesian()], marks: [cell1D], interactions: [cellInteraction]),
      );
      final cellView = cellController.context!.viewManager.markViewMap[cell1D]!;
      final cellLeaf = cellView
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Mon');
      final cellMenu = _captureMenu(
        cellController.context!,
        cellInteraction,
        cellView.localToGlobal(cellLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(cellMenu.title, 'Mon');
      expect(cellMenu.itemList.single.title, 'count');
      expect(cellMenu.itemList.single.desc, '42');
      await _disposeChart(tester, cellController);
    });

    testWidgets('未配置 TooltipItemSpec 时支持横向箱线图、对称变换差值与数据驱动回退维度优先', (tester) async {
      // 1. 横向 BoxPlot：X 为五数列表，Y 为分类，标题取 Y，条目展开为 min..max
      final hBoxMark = BoxMark<Map<String, Object>>(
        boxType: BoxType.boxplot,
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'stats', accessor: (row, _) => row['stats']),
          Encoder.of(dim: Dim.y, fieldName: 'group', accessor: (row, _) => row['group']),
        ],
        dataProvider: ConstDataProvider([
          {
            'group': 'G1',
            'stats': [10, 20, 30, 40, 50],
          },
        ]),
        animation: null,
      );
      final hBoxInteraction = TooltipInteraction(shared: false, wait: Duration.zero);
      final hBoxController = ChartController();
      await _pumpChart(
        tester,
        hBoxController,
        ChartOption(coord: [Cartesian()], marks: [hBoxMark], interactions: [hBoxInteraction]),
      );
      final hBoxView = hBoxController.context!.viewManager.markViewMap[hBoxMark]!;
      final hBoxLeaf = hBoxView.getAllElements().whereType<LeafElement>().first;
      final hBoxMenu = _captureMenu(
        hBoxController.context!,
        hBoxInteraction,
        hBoxView.localToGlobal(hBoxLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(hBoxMenu.title, 'G1');
      expect(hBoxMenu.itemList.map((e) => e.title), ['min', 'q1', 'median', 'q3', 'max']);
      expect(hBoxMenu.itemList.map((e) => e.desc), ['10', '20', '30', '40', '50']);
      await _disposeChart(tester, hBoxController);

      // 2. SymmetryTransform（漏斗/居中柱图）：展示真实切片差值而非偏移后的上界
      final funnelMark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'stage', accessor: (row, _) => row['stage']),
          Encoder.of(dim: Dim.y, fieldName: 'users', accessor: (row, _) => row['users']),
        ],
        transforms: const [SymmetryTransform()],
        dataProvider: ConstDataProvider([
          {'stage': 'Visit', 'users': 100},
          {'stage': 'Order', 'users': 40},
        ]),
        animation: null,
      );
      final funnelInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final funnelController = ChartController();
      await _pumpChart(
        tester,
        funnelController,
        ChartOption(coord: [Cartesian()], marks: [funnelMark], interactions: [funnelInteraction]),
      );
      final funnelView = funnelController.context!.viewManager.markViewMap[funnelMark]!;
      final orderLeaf = funnelView
          .getAllElements()
          .whereType<LeafElement>()
          .firstWhere((e) => e.datum.rowDimData(Dim.x) == 'Order');
      final funnelMenu = _captureMenu(
        funnelController.context!,
        funnelInteraction,
        funnelView.localToGlobal(orderLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(funnelMenu.title, 'Order');
      expect(funnelMenu.itemList.single.title, 'users');
      expect(funnelMenu.itemList.single.desc, '40');
      await _disposeChart(tester, funnelController);

      // 3. 常量 PaintStyle 与常量 width 不会干扰回退推断，优先展示数据驱动字段
      final constStyledMark = IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'day', accessor: (row, _) => row['day']),
          Encoder.of(dim: Dim.y, fieldName: 'amount', accessor: (row, _) => row['amount']),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: fw.Color(0xFF3285F9)),
          ),
        ],
        dataProvider: ConstDataProvider([
          {'day': 'Fri', 'amount': 64},
        ]),
        animation: null,
      );
      final constStyledInteraction = TooltipInteraction(shared: true, wait: Duration.zero);
      final constStyledController = ChartController();
      await _pumpChart(
        tester,
        constStyledController,
        ChartOption(coord: [Cartesian()], marks: [constStyledMark], interactions: [constStyledInteraction]),
      );
      final constStyledView = constStyledController.context!.viewManager.markViewMap[constStyledMark]!;
      final constStyledLeaf = constStyledView.getAllElements().whereType<LeafElement>().first;
      final constStyledMenu = _captureMenu(
        constStyledController.context!,
        constStyledInteraction,
        constStyledView.localToGlobal(constStyledLeaf.boundary.boxCenter, includeScroll: true),
      )!;
      expect(constStyledMenu.title, 'Fri');
      expect(constStyledMenu.itemList.single.title, 'amount');
      expect(constStyledMenu.itemList.single.desc, '64');
      await _disposeChart(tester, constStyledController);
    });
  });
}
