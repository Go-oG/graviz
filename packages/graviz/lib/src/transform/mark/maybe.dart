import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

final class MaybeSeriesTransform extends MarkTransform {
  const MaybeSeriesTransform();

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  FutureOr<List<Datum>> onPostScaled(
    Context context,
    Mark mark,
    List<Datum> input,
    TransformScope scope,
  ) {
    if (DataFrame.isSimplePosition(context, mark)) {
      for (final datum in input) {
        datum.series = SeriesHelper.defaultKey;
      }
    } else {
      SeriesHelper.groupDatum(input);
    }
    return input;
  }
}

final class MaybeSizeTransform extends MarkTransform {
  final Size size;

  const MaybeSizeTransform({this.size = const Size.square(6)});

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  List<Datum> onPostScaled(
    Context context,
    Mark<dynamic> mark,
    List<Datum> input,
    TransformScope scope,
  ) {
    for (final datum in input) {
      final width = datum.width;
      final height = datum.height;
      datum.width = width ?? size.width;
      datum.height = height ?? size.height;
    }
    return input;
  }
}

final class MaybeKeyTransform extends MarkTransform {
  const MaybeKeyTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (input.isEmpty || input.any((row) => row[Dim.animationKey] != null)) {
      return input;
    }
    final dims = Dims.defaultValues
        .where((dim) => dim != Dim.animationKey)
        .where((dim) => input.any((row) => row[dim] != null));
    for (final row in input) {
      row[Dim.animationKey] = dims.map((dim) => row[dim]).where((value) => value != null).join('-');
    }
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeZeroY1Transform extends MarkTransform {
  const MaybeZeroY1Transform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    return _setDefaultDim(input, Dim.y1, 0);
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeZeroXTransform extends MarkTransform {
  const MaybeZeroXTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    return _setDefaultDim(input, Dim.x, 0);
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeZeroYTransform extends MarkTransform {
  const MaybeZeroYTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    return _setDefaultDim(input, Dim.y, 0);
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeIdentityYTransform extends MarkTransform {
  const MaybeIdentityYTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (input.isEmpty || input.any((row) => row[Dim.y1] != null)) return input;
    for (final row in input) {
      row[Dim.y1] = row[Dim.y];
    }
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeIdentityXTransform extends MarkTransform {
  const MaybeIdentityXTransform();

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (input.isEmpty || input.any((row) => row[Dim.x1] != null)) return input;
    for (final row in input) {
      row[Dim.x1] = row[Dim.x];
    }
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

final class MaybeZeroPaddingTransform extends MarkTransform {
  const MaybeZeroPaddingTransform();

  @override
  Map<Encoder, Scale> onAdjustScales(
    Context context,
    Mark mark,
    List<Datum> input,
    Map<Encoder, Scale> scales,
  ) {
    final result = Map<Encoder, Scale>.from(scales);
    _zeroBandPadding(context, mark, Dim.x, result);
    _zeroBandPadding(context, mark, Dim.y, result);
    return result;
  }

  void _zeroBandPadding(
    Context context,
    Mark mark,
    Dim dim,
    Map<Encoder, Scale> scales,
  ) {
    final encoder = context.encodeManager.get(mark, dim);
    if (encoder == null) return;
    final scale = scales[encoder];
    if (scale is BandScale) {
      scales[encoder] = ScaleAdapter.copyBandWith(
        scale,
        innerPadding: 0,
        outerPadding: 0,
        axisMode: BandMode.bb,
      );
    }
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

List<DataRow> _setDefaultDim(List<DataRow> input, Dim dim, Object? value) {
  if (input.isEmpty || input.any((row) => row[dim] != null)) return input;
  for (final row in input) {
    row[dim] = value;
  }
  return input;
}
