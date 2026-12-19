import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

/// 按下时固定轴方向、比例尺和原始行
/// 后续布局可能替换整个图元集合
final class PointDrag<D> {
  final int pointer;
  final MarkView view;
  final Offset start;
  final Offset scale;
  final PointMoveRows<D> rows;
  final MoveAxis<D>? x;
  final MoveAxis<D>? y;
  final D Function(Offset)? custom;
  final int rowIndex;
  final MoveGuide guide;

  PointDrag(
    this.pointer,
    this.view,
    this.start,
    this.scale,
    this.rows,
    this.x,
    this.y,
    this.custom,
    this.rowIndex,
    this.guide,
  );

  static PointDrag<T>? begin<T>(
    PointDragEditInteraction<T> interaction,
    MarkView view,
    Datum datum,
    PointerDownEvent event,
  ) {
    final rows = PointMoveRows.of<T>(view.mark as Mark<T>, datum);
    if (rows == null) return null;
    final start = event.localPosition;
    final scale = view.coord.contentScale;
    final local = view.globalToLocal(start, includeScroll: true);
    final custom = interaction.updateByDelta;
    final x = MoveAxis.build(view, datum, local, rows, Dim.x, interaction);
    final y = MoveAxis.build(view, datum, local, rows, Dim.y, interaction);
    if (custom == null && x == null && y == null) return null;
    return PointDrag(
      event.pointer,
      view,
      start,
      scale,
      rows,
      x,
      y,
      custom == null ? null : (delta) => custom(rows.original[rows.index]!.data, datum, delta),
      rows.selectedRow ?? datum.rowData.index,
      MoveGuide.build(
        view,
        datum,
        start,
        interaction.marks,
        rows.selectedRow,
        axis: x != null && y == null ? AxisDim.x : AxisDim.y,
      ),
    );
  }

  bool get valid => !view.isDisposed && view.isInteractive && rows.current;

  Offset changeAt(Offset position) {
    final diff = position - start;
    final delta = Offset(diff.dx / scale.dx, diff.dy / scale.dy);
    return custom != null ? delta : Offset(x?.change(delta) ?? 0, y?.change(delta) ?? 0);
  }

  PointPreview preview(Offset change, int precision) {
    if (custom != null) {
      final offset = Offset(change.dx * scale.dx, change.dy * scale.dy);
      return guide.draw(
        start + offset,
        'Δx ${offset.dx.toStringAsFixed(precision)}  Δy ${offset.dy.toStringAsFixed(precision)} px',
      );
    }
    final label = [
      if (x != null) x!.value(change.dx).toStringAsFixed(precision),
      if (y != null) y!.value(change.dy).toStringAsFixed(precision),
    ].join(', ');
    return guide.draw(guide.position(x?.position(change.dx), y?.position(change.dy)), label);
  }

  void commit(Offset change) {
    final next = Map.of(rows.original);
    if (custom != null) {
      next[rows.index] = (data: custom!(change), edits: const {});
    } else {
      x?.write(next, change.dx);
      y?.write(next, change.dy);
    }
    if (!rows.current) return;
    final manager = view.context.scaleManager;
    if (custom != null || change.dx != 0) manager.includeEditedValues(view.xBinding);
    if (custom != null || change.dy != 0) manager.includeEditedValues(view.yBinding);
    rows.commit(next);
  }
}
