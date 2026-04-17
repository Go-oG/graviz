import 'package:graviz/graviz.dart';

bool isPolarFullCircleBandScale(Scale? scale, {required bool isFullCircle}) {
  if (!isFullCircle) {
    return false;
  }
  if (scale is! BandScale) {
    return false;
  }
  if (scale.range.length < 2) {
    return false;
  }
  bool b = (scale.range.first - 0).abs() <= kAccuracy && (scale.range.last - 1).abs() <= kAccuracy;
  if (!b) {
    return false;
  }
  return ScaleAdapter.bandModeOf(scale) == BandMode.bb;
}

List<ScaleBand> polarFullCircleBands(BandScale scale) {
  final count = scale.domain.length;
  if (count == 0) {
    return const [];
  }
  return [
    for (var i = 0; i < count; i++) ScaleBand(index: i, allBandCount: count, start: i / count, end: (i + 1) / count),
  ];
}

List<ScaleData> polarFullCircleData(BandScale scale) {
  final domains = scale.domain;
  final count = domains.length;
  if (count == 0) {
    return const [];
  }
  final bands = polarFullCircleBands(scale);
  return [
    for (var i = 0; i < count; i++)
      ScaleData(index: i, allIndex: count, pos: Normalized(i / count), band: bands[i], value: domains[i]),
  ];
}

double normalizePolarAxisSlot(double t, {required bool isFullCircle}) {
  if (!t.isFinite) {
    return 0.0;
  }
  if (isFullCircle && t.abs() <= kAccuracy) {
    return 0.0;
  }
  if (isFullCircle && (t - 1.0).abs() <= kAccuracy) {
    return 1.0;
  }
  if (isFullCircle) {
    var v = t % 1.0;
    if (v < 0) v += 1.0;
    return v;
  }
  return t.clamp(0.0, 1.0);
}

List<double> polarAngleBandSlots(List<ScaleBand> bands, {required bool isFullCircle}) {
  if (bands.isEmpty) {
    return const [];
  }
  final result = <double>[];
  for (var i = 0; i < bands.length; i++) {
    result.add(normalizePolarAxisSlot(bands[i].start, isFullCircle: isFullCircle));
  }
  if (!isFullCircle || (bands.last.end.value - 1.0).abs() <= kAccuracy) {
    result.add(normalizePolarAxisSlot(bands.last.end, isFullCircle: isFullCircle));
  }
  return result;
}
