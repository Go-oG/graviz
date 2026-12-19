import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

final class EncoderManager implements Disposable {
  final Map<Mark, ChannelSet> _channelMaps = {};
  final Map<Mark, Map<Dim, Encoder>> _encoderMaps = {};

  EncoderManager(ChartOption option) {
    sync(option);
  }

  void sync(ChartOption option) {
    syncMarks(option.marks);
  }

  void syncMarks(List<Mark> marks) {
    final active = marks.toSet();
    final retired = Set<Channel>.identity();
    for (final mark in _channelMaps.keys.where((m) => !active.contains(m)).toList()) {
      retired.addAll(remove(mark)!.channelList);
    }
    for (final mark in marks) {
      final previous = _encoderMaps[mark];
      if (previous != null) {
        if (_sameEncoders(previous, mark.encoders)) continue;
        retired.addAll(remove(mark)!.channelList);
      }
      _addMark(mark);
    }
    if (retired.isEmpty) return;
    for (final channels in _channelMaps.values) {
      retired.removeAll(channels.channelList);
    }
    for (final channel in retired) {
      channel.dispose();
    }
  }

  // Mark 可以原地替换编码器，ScaleBinding 按实例匹配，不能依赖 Encoder 的维度相等性。
  bool _sameEncoders(Map<Dim, Encoder> previous, List<Encoder> current) {
    if (previous.length != current.length) {
      // 重复维度由最后一个编码器覆盖，与 _FrameEncoder 的选择保持一致。
      final unique = {for (final encoder in current) encoder.dim: encoder};
      if (previous.length != unique.length) return false;
      current = unique.values.toList(growable: false);
    }
    var i = 0;
    for (final encoder in previous.values) {
      if (!identical(encoder, current[i++])) return false;
    }
    return true;
  }

  void _addMark(Mark mark) {
    final encoderMap = <Dim, Encoder>{};
    for (final encoder in mark.encoders) {
      encoderMap[encoder.dim] = encoder;
    }
    _encoderMaps[mark] = Map.unmodifiable(encoderMap);
    _channelMaps[mark] = ChannelSet(encoderMap.values);
  }

  Encoder? get(Mark mark, Dim dim) {
    final channelEncoder = _channelMaps[mark]?.get(dim)?.encoder;
    if (channelEncoder != null) {
      return channelEncoder;
    }
    return _encoderMaps[mark]?[dim];
  }

  Encoder<T>? getTyped<T>(Mark mark, Dim dim) {
    final value = get(mark, dim);
    return value is Encoder<T> ? value : null;
  }

  Channel? getChannel(Mark mark, Dim dim) => _channelMaps[mark]?.get(dim);

  Iterable<Encoder> encoders(Mark mark) {
    return _encoderMaps[mark]?.values ?? [];
  }

  ChannelSet? channelSet(Mark mark) => _channelMaps[mark];

  Iterable<Channel>? channelList(Mark mark) => _channelMaps[mark]?.channelList;

  ChannelSet? remove(Mark mark) {
    final removed = _channelMaps.remove(mark);
    _encoderMaps.remove(mark);
    return removed;
  }

  @override
  void dispose() {
    for (final channelSet in _channelMaps.values) {
      channelSet.dispose();
    }
    _channelMaps.clear();
    _encoderMaps.clear();
  }
}

/// 负责构建和管理每个Dim 对应的Channel
/// 对于x/y维度的Channel 各自有且只有一个Channel 内部已经做了hook处理
final class ChannelSet implements Disposable {
  final Map<Dim, Channel> _channelMap = {};
  late final List<Channel> channelList;

  ChannelSet(Iterable<Encoder> encoders) {
    final List<Encoder> xList = [];
    final List<Encoder> yList = [];
    final List<Encoder> encoderList = [];

    ///分离出 x 和y 维度的
    for (final encoder in encoders) {
      final dim = encoder.dim;
      if (dim.isXPos) {
        xList.add(encoder);
      } else if (dim.isYPos) {
        yList.add(encoder);
      } else {
        encoderList.add(encoder);
      }
    }

    for (final encoder in encoderList) {
      final channel = chartFactory.channelFactory.build(encoder);
      if (channel != null) {
        _channelMap[encoder.dim] = channel;
      }
    }

    void appendPosChannel(List<Encoder> list) {
      if (list.isEmpty) {
        return;
      }
      final e = _selectEncoder(list);
      final channel = chartFactory.channelFactory.build(e)!;
      final dim = e.dim.isXPos ? Dim.x : Dim.y;
      _channelMap[dim] = channel;
    }

    appendPosChannel(xList);
    appendPosChannel(yList);

    final list = _channelMap.values.toList()..sort((a, b) => a.encoder.dim.priority.compareTo(b.encoder.dim.priority));
    channelList = List.unmodifiable(list);
  }

  Channel? get(Dim dim) {
    if (dim.isXPos) {
      dim = Dim.x;
    } else if (dim.isYPos) {
      dim = Dim.y;
    }
    return _channelMap[dim];
  }

  @override
  void dispose() {
    for (final channel in _channelMap.values) {
      channel.dispose();
    }
    _channelMap.clear();
  }

  static Encoder _selectEncoder(List<Encoder> list) {
    var v = list.lastWhereOrNull((e) => e.scaleId?.isNotEmpty == true);
    if (v != null) {
      return v;
    }
    v = list.lastWhereOrNull((e) => e.scale != null);

    return v ?? list.last;
  }
}

mixin EncodeMixin on ContextProvider {
  ScaleBinding? scaleBindingOf(Mark mark, Dim dim) {
    final encoder = encoderOf(mark, dim);
    if (encoder == null) {
      return null;
    }
    return ScaleBinding(mark: mark, encoder: encoder);
  }

  Encoder? encoderOf(Mark mark, Dim dim) {
    return context.encodeManager.get(mark, dim) ?? _encoderFromMark(mark, dim);
  }

  Channel? channelOf(Mark mark, Dim dim) => context.encodeManager.getChannel(mark, dim);

  Scale? scaleOf(Mark mark, Dim dim) => context.scaleManager.get(mark, encoderOf(mark, dim));

  Encoder? _encoderFromMark(Mark mark, Dim dim) {
    final list = <Encoder>[];
    for (final encoder in mark.encoders) {
      final encoderDim = encoder.dim;
      if (dim.isXPos && encoderDim.isXPos) {
        list.add(encoder);
      } else if (dim.isYPos && encoderDim.isYPos) {
        list.add(encoder);
      } else if (encoderDim == dim) {
        list.add(encoder);
      }
    }
    return list.isEmpty ? null : ChannelSet._selectEncoder(list);
  }
}
