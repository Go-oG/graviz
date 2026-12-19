import 'package:graviz/graviz.dart';

///===========Channel构建者=============

typedef ChannelBuilder = Channel Function(Encoder encoder);

final class ChannelFactory {
  static final _posSets = Set.unmodifiable([Dim.x, Dim.x0, Dim.x1, Dim.y, Dim.y0, Dim.y1]);
  static final _sizeSets = Set.unmodifiable([
    Dim.width,
    Dim.height,
    Dim.maxWidth,
    Dim.maxHeight,
    Dim.minWidth,
    Dim.minHeight,
  ]);

  final Map<Encoder, ChannelBuilder> _builderMap = {};

  ChannelFactory();

  void register(Encoder encoder, ChannelBuilder builder) {
    _builderMap[encoder] = builder;
  }

  void remove(Dim dim) {
    _builderMap.removeWhere((encoder, _) => encoder.dim == dim);
  }

  Channel? build(Encoder encoder) {
    final builder = _builderMap[encoder];
    if (builder != null) {
      return builder(encoder)..usesDomainDiff = true;
    }

    final dim = encoder.dim;
    if (_posSets.contains(dim)) {
      return PositionChannel(encoder);
    }
    if (_sizeSets.contains(dim)) {
      return SizeChannel(encoder);
    }
    if (dim == Dim.shape) {
      return ShapeChannel(encoder);
    }
    if (dim == Dim.style) {
      return StyleChannel(encoder);
    }
    if (dim == Dim.series) {
      return SeriesChannel(encoder);
    }
    if (dim == Dim.opacity) {
      return OpacityChannel(encoder);
    }
    if (dim == Dim.group) {
      return GroupChannel(encoder);
    }
    if (dim == Dim.label) {
      return LabelChannel(encoder);
    }
    if (dim == Dim.index) {
      return IndexChannel(encoder);
    }

    switch (dim) {
      case Dim.animationKey:
        return AnimationKeyChannel(encoder);
      case Dim.enterType:
      case Dim.updateType:
      case Dim.exitType:
        return AnimateTypeChannel(encoder);
      case Dim.enterEasing:
      case Dim.updateEasing:
      case Dim.exitEasing:
        return AnimationEasingChannel(encoder);
      case Dim.enterDuration:
      case Dim.updateDuration:
      case Dim.exitDuration:
        return AnimationDurationChannel(encoder);
      case Dim.enterDelay:
      case Dim.updateDelay:
      case Dim.exitDelay:
        return AnimationDelayChannel(encoder);
    }

    return null;
  }
}
