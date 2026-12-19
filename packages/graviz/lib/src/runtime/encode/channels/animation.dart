import 'package:flutter/animation.dart';
import 'package:graviz/graviz.dart' hide Curve;

final class AnimationKeyChannel<T> extends StringDiscreteChannel implements RangeFillChannel {
  AnimationKeyChannel(super.encoder);
}

final class AnimateTypeChannel extends VisualChannel<AnimationTransform> implements RangeFillChannel {
  AnimateTypeChannel(super.encoder);

  @override
  AnimationTransform? parseToAttr(Mark mark, Object? v) {
    if (v is AnimationTransform) {
      return v;
    }
    return _parseAlias(v, animationAliasMap);
  }

  @override
  List<AnimationTransform> defaultRangeValues(Context context, DataType? dataType) {
    return animationAliasMap.values.toList();
  }
}

final class AnimationEasingChannel extends VisualChannel<Curve> implements RangeFillChannel {
  AnimationEasingChannel(super.encoder);

  @override
  Curve? parseToAttr(Mark mark, Object? v) {
    if (v is Curve) {
      return v;
    }
    return _parseAlias(v, curveAliasMap);
  }

  @override
  List<Curve> defaultRangeValues(Context context, DataType? dataType) {
    return curveAliasMap.values.toList();
  }
}

abstract class AnimationTimeChannel extends VisualChannel<Duration> {
  AnimationTimeChannel(super.encoder);

  @override
  bool get forceUseScale => true;

  @override
  Duration? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    if (v is Duration) return v;
    if (v is num && v.isFinite) return Duration(milliseconds: v.round());
    return null;
  }

  @override
  Object? normalizeScaleValue(Object? value) {
    if (value is Duration) {
      return value.inMilliseconds;
    }
    return value;
  }
}

final class AnimationDurationChannel extends AnimationTimeChannel implements RangeFillChannel {
  AnimationDurationChannel(super.encoder);

  @override
  List<Duration> defaultRangeValues(Context context, DataType? dataType) {
    final values = context.option.theme.animDurationRange;
    return [values.first, values.second];
  }
}

final class AnimationDelayChannel extends AnimationTimeChannel implements RangeFillChannel {
  AnimationDelayChannel(super.encoder);

  @override
  List<Duration> defaultRangeValues(Context context, DataType? dataType) {
    final values = context.option.theme.delayRange;
    return [values.first, values.second];
  }
}

T? _parseAlias<T>(Object? value, Map<String, T> aliasMap) {
  if (value is String) {
    return aliasMap[value];
  }
  return null;
}
