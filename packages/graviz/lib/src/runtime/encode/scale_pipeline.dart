import 'dart:async';

import 'package:graviz/graviz.dart';

final class ScalePipeline {
  ScaleBuildResult? fullBuild(Context context, List<Mark> marks) {
    if (marks.isEmpty) return null;
    return context.scaleManager.syncBuildScales(
      context,
      marks,
      dirtyMarks: null,
    );
  }

  ScaleBuildResult? incrementalBuild(
    Context context,
    List<Mark> marks,
    UniqueList<Mark> dirtyMarks,
  ) {
    if (dirtyMarks.isEmpty) return null;
    return context.scaleManager.syncBuildScales(
      context,
      marks,
      dirtyMarks: dirtyMarks,
    );
  }

  UniqueList<Mark> applyTransformsBefore(
    Context context,
    Iterable<Mark> marks,
    Map<Mark, DataFrame> frames,
  ) {
    final overrides = <ScaleBinding, Scale>{};
    for (final mark in marks) {
      final frame = frames[mark];
      if (frame == null) {
        continue;
      }
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      final channelList = context.encodeManager.channelSet(mark)?.channelList;
      if (channelList == null || channelList.isEmpty) {
        continue;
      }

      final currentScales = <Encoder, Scale>{};
      for (final channel in channelList) {
        final scale = context.scaleManager.get(mark, channel.encoder);
        if (scale != null) {
          currentScales[channel.encoder] = scale;
        }
      }
      if (currentScales.isEmpty) {
        continue;
      }

      Map<Encoder, Scale> transformedScales = Map<Encoder, Scale>.from(
        currentScales,
      );
      final datumList = frame.datumList;
      for (final transform in transforms) {
        final next = transform.onAdjustScales(
          context,
          mark,
          datumList,
          transformedScales,
        );
        transformedScales = next;
      }

      for (final entry in transformedScales.entries) {
        final oldScale = currentScales[entry.key];
        if (oldScale == null || oldScale != entry.value) {
          overrides[ScaleBinding(mark: mark, encoder: entry.key)] = entry.value;
        }
      }
    }

    if (overrides.isEmpty) {
      return UniqueList<Mark>();
    }
    return context.scaleManager.overrideScales(overrides);
  }

  FutureOr<UniqueList<Mark>> applyTransformsPost(
    Context context,
    Iterable<Mark> marks,
    Map<Mark, DataFrame> frames,
  ) {
    final markList = marks is List<Mark> ? marks : marks.toList(growable: false);
    var hasTransform = false;
    for (final mark in markList) {
      if (mark.transforms.isNotEmpty) {
        hasTransform = true;
        break;
      }
    }
    if (!hasTransform) {
      return UniqueList<Mark>();
    }

    final affectedMarks = UniqueList<Mark>();
    final requestedMarks = markList.toSet();
    final scope = TransformScope(
      context: context,
      requestedMarks: requestedMarks,
      frames: frames,
    );

    for (var m = 0; m < markList.length; m++) {
      final mark = markList[m];
      final frame = frames[mark];
      if (frame == null) {
        continue;
      }
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      final datumList = frame.datumList;
      var nextMarks = datumList;
      for (var t = 0; t < transforms.length; t++) {
        final result = transforms[t].onPostScaled(context, mark, nextMarks, scope);
        if (result is Future<List<Datum>>) {
          return _finishPostScaledAsync(
            context: context,
            markList: markList,
            frames: frames,
            scope: scope,
            affectedMarks: affectedMarks,
            markIndex: m,
            transformIndex: t + 1,
            pendingMarks: result,
          );
        }
        nextMarks = result;
      }
      _commitPostScaledFrame(mark, frame, nextMarks, frames, affectedMarks);
    }

    for (var m = 0; m < markList.length; m++) {
      final mark = markList[m];
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      for (var t = 0; t < transforms.length; t++) {
        final result = transforms[t].onPostScaledComplete(scope, mark);
        if (result is Future<Iterable<Mark>>) {
          return _finishPostCompleteAsync(
            markList: markList,
            scope: scope,
            affectedMarks: affectedMarks,
            markIndex: m,
            transformIndex: t + 1,
            pendingAffected: result,
          );
        }
        affectedMarks.addAll(result);
      }
    }

    return affectedMarks;
  }

  Future<UniqueList<Mark>> _finishPostScaledAsync({
    required Context context,
    required List<Mark> markList,
    required Map<Mark, DataFrame> frames,
    required TransformScope scope,
    required UniqueList<Mark> affectedMarks,
    required int markIndex,
    required int transformIndex,
    required Future<List<Datum>> pendingMarks,
  }) async {
    final currentMark = markList[markIndex];
    final currentFrame = frames[currentMark]!;
    final currentTransforms = currentMark.transforms;
    var nextMarks = await pendingMarks;
    for (var t = transformIndex; t < currentTransforms.length; t++) {
      nextMarks = await currentTransforms[t].onPostScaled(context, currentMark, nextMarks, scope);
    }
    _commitPostScaledFrame(currentMark, currentFrame, nextMarks, frames, affectedMarks);

    for (var m = markIndex + 1; m < markList.length; m++) {
      final mark = markList[m];
      final frame = frames[mark];
      if (frame == null) {
        continue;
      }
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      var markDatums = frame.datumList;
      for (final transform in transforms) {
        markDatums = await transform.onPostScaled(context, mark, markDatums, scope);
      }
      _commitPostScaledFrame(mark, frame, markDatums, frames, affectedMarks);
    }

    for (final mark in markList) {
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      for (final transform in transforms) {
        affectedMarks.addAll(await transform.onPostScaledComplete(scope, mark));
      }
    }
    return affectedMarks;
  }

  Future<UniqueList<Mark>> _finishPostCompleteAsync({
    required List<Mark> markList,
    required TransformScope scope,
    required UniqueList<Mark> affectedMarks,
    required int markIndex,
    required int transformIndex,
    required Future<Iterable<Mark>> pendingAffected,
  }) async {
    affectedMarks.addAll(await pendingAffected);
    final currentMark = markList[markIndex];
    final currentTransforms = currentMark.transforms;
    for (var t = transformIndex; t < currentTransforms.length; t++) {
      affectedMarks.addAll(await currentTransforms[t].onPostScaledComplete(scope, currentMark));
    }
    for (var m = markIndex + 1; m < markList.length; m++) {
      final mark = markList[m];
      final transforms = mark.transforms;
      if (transforms.isEmpty) {
        continue;
      }
      for (final transform in transforms) {
        affectedMarks.addAll(await transform.onPostScaledComplete(scope, mark));
      }
    }
    return affectedMarks;
  }

  void _commitPostScaledFrame(
    Mark mark,
    DataFrame frame,
    List<Datum> nextMarks,
    Map<Mark, DataFrame> frames,
    UniqueList<Mark> affectedMarks,
  ) {
    if (_sameMarkSequenceIdentity(frame.datumList, nextMarks)) {
      return;
    }
    affectedMarks.add(mark);
    frames[mark] = frame.copyWith(nextMarks);
  }

  bool _sameMarkSequenceIdentity(List source, List target) {
    if (identical(source, target)) return true;
    if (source.length != target.length) return false;
    for (int i = 0; i < source.length; i++) {
      if (!identical(source[i], target[i])) {
        return false;
      }
    }
    return true;
  }
}
