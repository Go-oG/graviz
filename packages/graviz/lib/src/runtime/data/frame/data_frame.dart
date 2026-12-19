import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

/// 单个 [Mark] 完成一次数据计算后得到的阶段性快照
///
/// 保留编码、前置变换和渲染各阶段的结果，供值域推断、差异比较和过滤使用。
final class DataFrame {
  /// 当前数据帧所属的 Mark
  final Mark mark;

  /// 构建时的原始行快照，保留行对象引用。
  final List providerRawDatas;

  /// Encoder 执行完成但尚未应用 PreBuild Transform 的数据行
  /// 用于区分编码阶段和变换阶段的数据结果
  final List<DataRow> beforeAdjustRowDatas;

  /// 完成所有 PreBuild Transform 和坐标专用展开后的数据行
  /// 后置变换和渲染过滤只替换 [datumList]，不改变此列表。
  final List<DataRow> rowDatas;

  /// 供属性填充 PostScaled Transform 和渲染阶段使用的 Datum
  final List<Datum> datumList;

  /// 重排过滤时保留全量编码结果，图例和系列配色不随选区变化。
  final List<Datum>? _unfiltered;
  List<Datum> get legendDatums => _unfiltered ?? datumList;
  bool get hasRelayoutFilter => _unfiltered != null;

  /// 构建时 DataProvider 的数据版本号
  ///
  /// 版本未变化说明数据源没有提交过任何修改，可直接据此跳过内容比较
  final int version;

  DataFrame({
    required this.mark,
    required this.providerRawDatas,
    required this.beforeAdjustRowDatas,
    required this.rowDatas,
    required this.datumList,
    required this.version,
    List<Datum>? unfiltered,
  }) : _unfiltered = unfiltered;

  /// 复用当前数据帧的原始数据和 DataRow 仅替换 Datum 列表
  ///
  /// 运行时过滤使用该方法派生渲染数据帧
  /// 因此过滤不会反向影响比例尺 图例和静态 Transform 的输入
  DataFrame copyWith(List<Datum> value) {
    return DataFrame(
      mark: mark,
      providerRawDatas: providerRawDatas,
      beforeAdjustRowDatas: beforeAdjustRowDatas,
      rowDatas: rowDatas,
      datumList: value,
      unfiltered: _unfiltered,
      version: version,
    );
  }

  /// 只有内置位置通道时，默认尺寸和系列与其他行无关，也不会调整比例尺。
  @internal
  static bool isSimplePosition(Context context, Mark mark) {
    final channels = context.encodeManager.channelSet(mark)?.channelList;
    return channels != null &&
        channels.isNotEmpty &&
        channels.every((channel) => channel is PositionChannel && !channel.usesDomainDiff) &&
        mark.encoders.every((encoder) => encoder.dim.isPosDim) &&
        hasOnlyDefaultTransforms(mark) &&
        context.compositionRuntime.markCoordMap[mark] is! Radar;
  }

  @internal
  static bool hasOnlyDefaultTransforms(Mark mark) =>
      mark.transforms.every((t) => t is MaybeSizeTransform || t is MaybeSeriesTransform);

  /// 从 Mark 的 DataProvider 构建完整数据帧
  ///
  /// [markIndex] 用于记录 Mark 在当前运行时中的稳定顺序
  /// 同步路径直接返回 [DataFrame]，仅在存在异步 [MarkTransform.onPreBuild] 时返回 [Future]
  static FutureOr<DataFrame> build<D>(Context context, Mark<D> mark, int markIndex, {DatumTester? filter}) {
    final provider = mark.dataProvider;
    final version = provider.version;
    final raw = provider.rowSnapshot;
    if (raw.isEmpty) {
      return DataFrame(
        mark: mark,
        providerRawDatas: raw,
        beforeAdjustRowDatas: const [],
        rowDatas: const [],
        datumList: const [],
        version: version,
      );
    }

    final encoder = _FrameEncoder(mark, markIndex);
    final transforms = mark.transforms;
    final needsPreBuild = !hasOnlyDefaultTransforms(mark);
    final original = List<DataRow>.generate(raw.length, encoder.encode, growable: false);
    final coord = context.compositionRuntime.markCoordMap[mark];

    final selected = filter == null
        ? original
        : <DataRow>[
            for (final (i, row) in original.indexed)
              if (filter(context, mark, encoder.datum(row, i))) row,
          ];
    DataFrame finish(List<DataRow> table) {
      if (needsPreBuild) {
        for (var i = 0; i < original.length; i++) {
          original[i] = original[i].endTransform()..freeze();
        }
      }
      if (filter != null && !needsPreBuild) {
        for (final row in original) {
          row.freeze();
        }
      }
      final rows = coord is Radar ? coord.expandRows(table) : table;
      final datums = List<Datum>.generate(rows.length, (index) {
        final row = rows[index];
        if (!row.isFreeze) row.freeze();
        final unchanged = index < original.length && identical(row, original[index]);
        return encoder.datum(row, index, unchanged: unchanged);
      }, growable: false);
      return DataFrame(
        mark: mark,
        providerRawDatas: raw,
        beforeAdjustRowDatas: original,
        rowDatas: rows,
        datumList: datums,
        unfiltered: filter == null
            ? null
            : List.generate(original.length, (i) => encoder.datum(original[i], i), growable: false),
        version: version,
      );
    }

    if (!needsPreBuild) return finish(selected);
    for (final row in original) {
      row.beginTransform();
    }

    // 变换可增删或重排行。遇到异步变换才挂起，后续同步步骤不会逐个创建 Future。
    FutureOr<DataFrame> apply(List<DataRow> table, int start) {
      for (var i = start; i < transforms.length; i++) {
        final result = transforms[i].onPreBuild(context, mark, table);
        if (result is Future<List<DataRow>>) {
          return result.then((rows) => apply(rows, i + 1));
        }
        table = result;
      }
      return finish(table);
    }

    return apply(List.of(selected), 0);
  }

  /// 仅在行序稳定且变换不依赖其他行时执行区间编码
  ///
  /// 仅重新编码并构造 [ranges] 内的 [DataRow] 与 [Datum]，非脏区间直接复用
  /// [oldFrame] 中已完成缩放属性填充的 [Datum]，编码开销为 O(k)，为保留旧帧仍需 O(n) 浅拷贝
  static DataFramePatchResult? tryPatchRanges<D>(
    Context context,
    Mark<D> mark,
    int markIndex,
    DataFrame oldFrame,
    List<IntRange> ranges,
  ) {
    if (ranges.isEmpty || !identical(mark, oldFrame.mark)) {
      return null;
    }
    if (oldFrame.hasRelayoutFilter || !hasOnlyDefaultTransforms(mark)) return null;
    // MaybeSeriesTransform 根据整列覆盖率和首次出现顺序分组。没有系列相关维度时，
    // 默认尺寸和默认系列都可按行填充，宽高、透明度、标签等通道也能复用未变行。
    if (mark.transforms.any((t) => t is MaybeSeriesTransform) && mark.encoders.any((e) => e.dim.effectLegend)) {
      return null;
    }
    if (context.compositionRuntime.markCoordMap[mark] is Radar) {
      return null;
    }

    final sourceVersion = mark.dataProvider.version;
    final List<D> rawDataSets = mark.dataProvider.rowSnapshot;
    final length = rawDataSets.length;
    if (length == 0 ||
        oldFrame.datumList.length != length ||
        oldFrame.rowDatas.length != length ||
        oldFrame.beforeAdjustRowDatas.length != length) {
      return null;
    }
    if (oldFrame.datumList.first.markIndex != markIndex) {
      return null;
    }

    final encoder = _FrameEncoder(mark, markIndex);
    final nextRows = List<DataRow>.of(oldFrame.rowDatas, growable: false);
    final nextDatums = List<Datum>.of(oldFrame.datumList, growable: false);
    final oldRangeDatums = <Datum>[];
    final newRangeDatums = <Datum>[];

    for (final range in ranges) {
      final start = range.start.clamp(0, length);
      final end = range.end.clamp(0, length);
      for (var i = start; i < end; i++) {
        final dr = encoder.encode(i)..freeze();
        final datum = encoder.datum(dr, i);
        oldRangeDatums.add(nextDatums[i]);
        newRangeDatums.add(datum);
        nextRows[i] = dr;
        nextDatums[i] = datum;
      }
    }

    if (oldRangeDatums.isEmpty) {
      return null;
    }

    final frame = DataFrame(
      mark: mark,
      providerRawDatas: rawDataSets,
      beforeAdjustRowDatas: nextRows,
      rowDatas: nextRows,
      datumList: nextDatums,
      version: sourceVersion,
    );
    return DataFramePatchResult(frame: frame, oldRangeDatums: oldRangeDatums, newRangeDatums: newRangeDatums);
  }

  /// 按顺序比较两个数据帧的 Datum 内容是否一致
  ///
  /// 顺序变化会影响布局和动画所以也被视为内容变化
  bool contentEquals(DataFrame frame) {
    if (datumList.length != frame.datumList.length) {
      return false;
    }
    for (var i = 0; i < datumList.length; i++) {
      if (!datumList[i].contentEquals(frame.datumList[i])) {
        return false;
      }
    }
    return true;
  }
}

/// 区间增量构建返回的新数据帧及脏区间新旧 [Datum] 对照
final class DataFramePatchResult {
  final DataFrame frame;
  final List<Datum> oldRangeDatums;
  final List<Datum> newRangeDatums;

  const DataFramePatchResult({required this.frame, required this.oldRangeDatums, required this.newRangeDatums});
}

/// 每帧只解析一次编码器和变换额外依赖的字段，逐行编码时不再按维度查表。
final class _FrameEncoder<D> {
  final Mark<D> mark;
  final int markIndex;
  final DataProvider<D> provider;
  final String idPrefix;
  List<String>? _idKeys;
  final List<Encoder<D>> encoders;
  final List<Dim> fields;

  factory _FrameEncoder(Mark<D> mark, int markIndex) {
    final byDim = {for (final encoder in mark.encoders) encoder.dim: encoder};
    final extra = {for (final step in mark.transforms) ...step.dataDimSets}..removeAll(byDim.keys);
    if (extra.isNotEmpty && mark is! Mark<Map<String, dynamic>>) {
      throw IllegalArgumentException('${mark.runtimeType} 缺少 Encoder ${extra.join(", ")}');
    }
    return _FrameEncoder._(mark, markIndex, byDim.values.toList(growable: false), extra.toList(growable: false));
  }

  _FrameEncoder._(this.mark, this.markIndex, this.encoders, this.fields)
    : provider = mark.dataProvider,
      idPrefix = '${mark.runtimeType}:Mark:';

  DataRow encode(int index) {
    final data = provider[index];
    final row = DataRow.of(rawData: data, index: index);
    for (final encoder in encoders) {
      row.set(encoder.dim, provider.encodedValue(index, encoder));
    }
    if (fields.isNotEmpty && data is Map) {
      for (final field in fields) {
        row.set(field, data[field.name]);
      }
    }
    return row;
  }

  Datum datum(DataRow row, int index, {bool unchanged = true}) {
    final key = row[Dim.animationKey];
    final raw = row.firstRawDataOf;
    final id = key != null ? IdUtil.idOf(key) : (raw == null ? null : provider.tryBuildId(raw));
    return Datum(
      id == null ? _fallbackId(row, unchanged) : '$idPrefix$id',
      mark: mark,
      markIndex: markIndex,
      rowData: row,
      index: index,
    );
  }

  // 原始编码行的字段相同，只排序一次。变换改写或新建的行须使用自己的字段。
  String _fallbackId(DataRow row, bool unchanged) {
    var keys = unchanged ? _idKeys : null;
    if (keys == null) {
      keys = row.keys.toList()..sort();
      if (unchanged) _idKeys = keys;
    }
    // 双字段是最常见的 x/y 编码，直接拼接可省去逐行创建的列表和 join 缓冲区。
    if (keys.length == 2) {
      return '$idPrefix${IdUtil.idOf(row[keys.first])}\$${IdUtil.idOf(row[keys.last])}';
    }
    final parts = [for (final key in keys) IdUtil.idOf(row[key])];
    return '$idPrefix${parts.join(r'$')}';
  }
}
