import 'package:graviz/graviz.dart';

Cartesian grid({List<AxisSpec>? axisStyles}) {
  return Cartesian(axisStyles: axisStyles ?? axes(CoordType.grid));
}

Polar polar({List<AxisSpec>? axisStyles}) {
  return Polar(axisStyles: axisStyles ?? axes(CoordType.polar));
}

Radar radar({List<AxisSpec>? axisStyles}) {
  return Radar(axisStyles: axisStyles ?? axes(CoordType.radar));
}

Theta theta({List<AxisSpec>? axisStyles}) {
  return Theta(axisStyles: axisStyles ?? axes(CoordType.theta));
}

Helix helix({List<AxisSpec>? axisStyles}) {
  return Helix(axisStyles: axisStyles ?? axes(CoordType.helix));
}

Parallel parallel({List<AxisSpec>? axisStyles}) {
  return Parallel(axisStyles: axisStyles ?? axes(CoordType.parallel));
}

Calendar calendar({required Pair<DateTime, DateTime> range, List<AxisSpec>? axisStyles}) {
  return Calendar(range: range, axisStyles: axisStyles ?? axes(CoordType.calendar));
}

ScaleSpec radarScale(List<Object> categories) =>
    ScaleSpec(domains: categories, bandAxisMode: BandMode.bb, innerPadding: 0);

ScaleSpec fixedScale(num min, num max, {double? interval, int splitCount = 5}) =>
    ScaleSpec(domains: [min, max], interval: interval, splitCount: splitCount, nice: false, start0: false);
