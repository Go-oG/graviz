import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('负值按输入反序堆叠且正值保持输入顺序', () {
    final rows = <DataRow>[_row(0, -13), _row(1, -59), _row(2, 21), _row(3, 7)];

    const StackMarkTransform().onPreBuild(_FakeContext(), _FakeMark(), rows);

    _expectRange(rows[0], -59, -72);
    _expectRange(rows[1], 0, -59);
    _expectRange(rows[2], 0, 21);
    _expectRange(rows[3], 21, 28);
    expect(rows.map((row) => row.index), [0, 1, 2, 3]);
  });
}

DataRow _row(int index, num value) {
  final row = DataRow(index: index);
  row
    ..set(Dim.x, 'John')
    ..set(Dim.y, value);
  return row;
}

void _expectRange(DataRow row, num start, num end) {
  expect(row[Dim.y0], start);
  expect(row[Dim.y1], end);
}

final class _FakeContext extends Fake implements Context {}

final class _FakeMark extends Fake implements Mark<dynamic> {}
