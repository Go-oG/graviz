import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

final class _RetryProvider extends DataProvider<double> {
  int attempts = 0;

  @override
  FutureOr<List<double>> onBuildDataTable() {
    attempts++;
    if (attempts == 1) {
      throw StateError('first init failed');
    }
    return const [1];
  }
}

void main() {
  test('SubSetTransform treats endIndex as inclusive and defaults to the tail', () {
    const input = [0, 1, 2, 3, 4];

    expect(const SubSetTransform<int>(2).transform(input), [2, 3, 4]);
    expect(const SubSetTransform<int>(2, 4).transform(input), [2, 3, 4]);
  });

  test('FoldTransform keeps only retained fields and output fields', () {
    final result =
        const FoldTransform({'a', 'b'}, retains: ['id']).transform([
              {'id': 1, 'a': 10, 'b': 20},
            ])
            as List<Map<String, Object?>>;

    expect(result, [
      {'id': 1, 'key': 'a', 'value': 10},
      {'id': 1, 'key': 'b', 'value': 20},
    ]);
  });

  test('GroupUtil.groupKey avoids float and delimiter collisions', () {
    expect(GroupUtil.groupKey([1.00000001]), isNot(GroupUtil.groupKey([1.00000002])));
    expect(GroupUtil.groupKey(['a|', 'b']), isNot(GroupUtil.groupKey(['a', '|b'])));
    expect(GroupUtil.groupKey([1]), isNot(GroupUtil.groupKey(['1'])));
  });

  test('TooltipInteraction registers tap for clickLock', () {
    expect(TooltipInteraction(clickLock: true).events, contains(TriggerEvent.tap));
  });

  test('RectBoundary.shortSide returns the smaller positive side', () {
    final boundary = RectBoundary.fromLTWH(0, 0, 100, 10);

    expect(boundary.shortSide, 10);
  });

  test('DataProviderManager retries a failed provider init', () async {
    final provider = _RetryProvider();
    final mark = PointMark<double>(encoders: const [], dataProvider: provider);
    final manager = DataProviderManager(onCommit: (_) {}, onError: (_, _, _) {});

    Object? firstError;
    try {
      await manager.sync([mark]);
    } catch (error) {
      firstError = error;
    }
    expect(firstError, isA<StateError>());
    await manager.sync([mark]);

    expect(provider.attempts, 2);
    expect(provider.value, [1]);

    manager.dispose();
    provider.dispose();
  });

  test('DodgeTransform orders visible series without rewriting series identity', () {
    final mark = PointMark<double>(encoders: const [], dataProvider: constData<double>([]));
    const seriesA = SeriesKey(index: 0, value: 'A', dim: Dim.series);
    const seriesB = SeriesKey(index: 1, value: 'B', dim: Dim.series);
    final datumA = _datum(mark, 'a', seriesA, 1);
    final datumB = _datum(mark, 'b', seriesB, 10);
    const transform = DodgeTransform(
      groupBy: [Dim.x],
      order: OrderTypeMarkSorter(OrderType.sum),
    );

    transform.apply([datumB, datumA]);

    expect(datumA.series, seriesA);
    expect(datumB.series, seriesB);
    expect(datumA.xList.first.pos.value, lessThan(datumB.xList.first.pos.value));
  });
}

Datum _datum(Mark<double> mark, String id, SeriesKey series, double y) {
  final row = DataRow.of(rawData: id, index: 0)
    ..[Dim.x] = 0.0
    ..[Dim.y] = y
    ..[Dim.series] = series;
  final datum = Datum(id, mark: mark, markIndex: 0, rowData: row, index: 0);
  datum
    ..series = series
    ..xList = [
      DatumPosition(
        type: ScaleType.band,
        band: ScaleBand(index: 0, allBandCount: 1, start: 0, end: 1),
        pos: const Normalized(0),
        value: 0.0,
      ),
    ];
  return datum;
}
