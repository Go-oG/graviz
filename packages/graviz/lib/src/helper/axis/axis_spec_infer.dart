import 'package:graviz/graviz.dart';

class AxisSpecInfer {
  static AxisSpec infer(CoordView coord, AxisDim axisDim, {AxisIndex? index, Scale? scale, Encoder? encoder}) {
    return switch (coord.coordType) {
      CoordType.grid => _gridAxis(
        axisDim,
        index: index,
        scale: scale,
        scaleId: encoder?.scaleId,
      ),
      CoordType.polar || CoordType.radar => _polarAxis(
        axisDim,
        scale: scale,
        scaleId: encoder?.scaleId,
      ),
      CoordType.theta ||
      CoordType.helix ||
      CoordType.calendar ||
      CoordType.custom => _hiddenAxis(axisDim, scaleId: encoder?.scaleId),
      CoordType.parallel => _parallelAxis(
        coord.coord,
        scaleId: encoder?.scaleId,
      ),
    };
  }

  static AxisSpec _gridAxis(
    AxisDim axisDim, {
    AxisIndex? index,
    Scale? scale,
    String? scaleId,
  }) {
    return _enabledAxis(
      isX: axisDim.isX,
      scaleId: scaleId,
      splitLine: _linearGrid(scale),
      align: _gridAlign(index),
    );
  }

  static AxisSpec _polarAxis(AxisDim axisDim, {Scale? scale, String? scaleId}) {
    final isX = axisDim.isX;
    return _enabledAxis(
      isX: isX,
      scaleId: scaleId,
      splitLine: isX ? null : _linearGrid(scale),
      align: isX ? Align.end : Align.center,
    );
  }

  static AxisSpec _parallelAxis(Coord coord, {String? scaleId}) {
    final isX = coord is Parallel ? coord.direction == AxisDir.vertical : true;
    return _enabledAxis(isX: isX, scaleId: scaleId, align: Align.center);
  }

  static AxisSpec _enabledAxis({
    required bool isX,
    String? scaleId,
    SplitLine? splitLine,
    Align align = Align.center,
  }) {
    if (isX) {
      return AxisSpec.ofX(
        scaleId: scaleId,
        line: null,
        label: const AxisLabel(padding: 4),
        tick: const AxisTick(inside: false),
        splitLine: splitLine,
        splitArea: null,
        align: align,
      );
    }
    return AxisSpec.ofY(
      scaleId: scaleId,
      line: null,
      label: const AxisLabel(padding: 4),
      tick: const AxisTick(inside: false),
      splitLine: splitLine,
      splitArea: null,
      align: align,
    );
  }

  static AxisSpec _hiddenAxis(AxisDim axisDim, {String? scaleId}) {
    if (axisDim.isX) {
      return AxisSpec.ofX(
        enable: false,
        scaleId: scaleId,
        line: null,
        label: null,
        tick: null,
        splitLine: null,
        splitArea: null,
      );
    }
    return AxisSpec.ofY(
      enable: false,
      scaleId: scaleId,
      line: null,
      label: null,
      tick: null,
      splitLine: null,
      splitArea: null,
    );
  }

  static Align _gridAlign(AxisIndex? index) {
    if (index == null || index.total <= 1) {
      return Align.start;
    }
    return index.index.isEven ? Align.start : Align.end;
  }

  static SplitLine? _linearGrid(Scale? scale) {
    if (scale == null || !scale.scaleType.isContinuous) {
      return null;
    }
    return const SplitLine();
  }
}
