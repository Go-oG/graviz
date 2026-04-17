import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('default slider builder emits filter actions', () {
    final action = const DefaultSliderActionBuilder().build(
      SliderActionContext(
        spec: const SliderSpec.x(),
        coord: Cartesian(transposed: true),
        visualDirection: AxisDim.y,
        state: const SliderState(
          range: NormalizedRange.full,
          scroll: 0,
          contentLength: 100,
          scrollEnabled: true,
          zoomEnabled: true,
        ),
        phase: SliderActionPhase.update,
        part: SliderPart.selection,
        targetRange: NormalizedRange.of(0.2, 0.8),
        localPosition: fw.Offset.zero,
      ),
    );

    expect(action, isA<SliderFilterAction>());
    final filterAction = action! as SliderFilterAction;
    expect(filterAction.direction, AxisDim.x);
  });

  testWidgets('slider filter only emits actions', (tester) async {
    final controller = ChartController();
    final coord = Cartesian();
    final option = ChartOption(
      marks: const [],
      coord: [coord],
      interactions: [SliderFilter(xRange: NormalizedRange.of(0.2, 0.8))],
    );

    await _pumpChart(tester, option, controller);

    expect(
      controller.context!.viewManager
          .coordViewOf(coord)!
          .dataViewportOf(AxisDim.x)
          .dataRange,
      NormalizedRange.full,
    );
    await _disposeChart(tester, controller);
  });

  testWidgets('slider view handles initial filter actions', (tester) async {
    final controller = ChartController();
    final coord = Cartesian(
      sliders: const [SliderSpec.x(actionBuilder: _NoopSliderActionBuilder())],
    );
    final option = ChartOption(
      marks: const [],
      coord: [coord],
      interactions: [SliderFilter(xRange: NormalizedRange.of(0.2, 0.8))],
    );

    await _pumpChart(tester, option, controller);

    final range = controller.context!.viewManager
        .coordViewOf(coord)!
        .dataViewportOf(AxisDim.x)
        .dataRange;
    expect(range.start.value, closeTo(0.2, 1e-9));
    expect(range.end.value, closeTo(0.8, 1e-9));
    await _disposeChart(tester, controller);
  });

  testWidgets('transposed slider view handles filter action', (tester) async {
    final controller = ChartController();
    final coord = Cartesian(
      transposed: true,
      sliders: const [SliderSpec.x(actionBuilder: _NoopSliderActionBuilder())],
    );
    final option = ChartOption(
      marks: const [],
      coord: [coord],
      interactions: const [],
    );

    await _pumpChart(tester, option, controller);

    final context = controller.context!;
    SliderFilterEvent? event;
    final subscription = context.eventDispatcher.listener<SliderFilterEvent>(
      (value) => event = value,
    );
    context.dispatchAction(
      context,
      SliderFilterAction(
        coord: coord,
        direction: AxisDim.x,
        range: NormalizedRange.of(0.3, 0.7),
      ),
    );

    final range = context.viewManager
        .coordViewOf(coord)!
        .dataViewportOf(AxisDim.x)
        .dataRange;
    expect(range.start.value, closeTo(0.3, 1e-9));
    expect(range.end.value, closeTo(0.7, 1e-9));
    expect(event?.direction, AxisDim.y);
    subscription.dispose();
    await _disposeChart(tester, controller);
  });
}

Future<void> _pumpChart(
  WidgetTester tester,
  ChartOption option,
  ChartController controller,
) async {
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.SizedBox(
        width: 400,
        height: 300,
        child: Chart(option, controller: controller),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _disposeChart(
  WidgetTester tester,
  ChartController controller,
) async {
  await tester.pumpWidget(const fw.SizedBox.shrink());
  controller.dispose();
}

class _NoopSliderActionBuilder implements SliderActionBuilder {
  const _NoopSliderActionBuilder();

  @override
  ChartAction? build(SliderActionContext details) => null;
}
