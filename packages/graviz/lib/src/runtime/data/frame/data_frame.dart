import 'dart:async';

import 'package:graviz/graviz.dart';

/// 单个 [Mark] 完成一次数据计算后得到的阶段性快照
///
/// 数据依次经过Provider 取数、编码、 PreBuild Transform 和 Datum 构建
/// 不同阶段的数据被同时保留以支持比例尺推断、数据Diff、渲染过滤
final class DataFrame {
  /// 当前数据帧所属的 Mark
  final Mark mark;

  /// 构建数据帧时从 DataProvider 读取的原始数据列表
  ///不包含 Encoder 和 MarkTransform 产生的字段
  final List providerRawDatas;

  /// Encoder 执行完成但尚未应用 PreBuild Transform 的数据行
  /// 用于区分编码阶段和变换阶段的数据结果
  final List<DataRow> beforeAdjustRowDatas;

  /// 完成所有 PreBuild Transform 和坐标专用展开后的数据行
  /// 该列表与 [datumList] 保持顺序对应
  final List<DataRow> rowDatas;

  /// 供属性填充 PostScaled Transform 和渲染阶段使用的 Datum
  final List<Datum> datumList;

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
  });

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
      version: version,
    );
  }

  /// 从 Mark 的 DataProvider 构建完整数据帧
  ///
  /// [markIndex] 用于记录 Mark 在当前运行时中的稳定顺序
  /// 同步路径直接返回 [DataFrame]，仅在存在异步 [MarkTransform.onPreBuild] 时返回 [Future]
  static FutureOr<DataFrame> build<D>(Context context, Mark<D> mark, int markIndex) {
    final sourceVersion = mark.dataProvider.version;
    final List<D> rawDataSets = mark.dataProvider.value;

    // 空数据仍返回结构完整的数据帧
    // 调用方无需为缺少阶段对象增加额外分支
    if (rawDataSets.isEmpty) {
      return DataFrame(
        mark: mark,
        providerRawDatas: rawDataSets,
        beforeAdjustRowDatas: const [],
        rowDatas: const [],
        datumList: const [],
        version: sourceVersion,
      );
    }

    final (:encoderMap, :allDimSet) = _resolveEncoders<D>(mark);

    // 将每条 Provider 数据编码为统一的 DataRow
    // DataRow 同时保留原始对象和它在 Provider 中的索引
    final rawTable = List<DataRow>.generate(
      rawDataSets.length,
      (index) => _encodeRow<D>(rawDataSets[index], index, allDimSet, encoderMap),
      growable: false,
    );

    final transforms = mark.transforms;
    if (transforms.isEmpty) {
      return _finalizeFrame<D>(
        context: context,
        mark: mark,
        markIndex: markIndex,
        sourceVersion: sourceVersion,
        rawDataSets: rawDataSets,
        rawTable: rawTable,
        table: rawTable,
      );
    }

    // Transform 可能修改列表和 DataRow，复制列表以保留变换前快照
    var table = List<DataRow>.from(rawTable);
    for (var i = 0; i < transforms.length; i++) {
      final result = transforms[i].onPreBuild(context, mark, table);
      if (result is Future<List<DataRow>>) {
        return _finishBuildAsync<D>(
          context: context,
          mark: mark,
          markIndex: markIndex,
          sourceVersion: sourceVersion,
          rawDataSets: rawDataSets,
          rawTable: rawTable,
          pendingTable: result,
          transforms: transforms,
          nextTransformIndex: i + 1,
        );
      }
      table = result;
    }

    return _finalizeFrame<D>(
      context: context,
      mark: mark,
      markIndex: markIndex,
      sourceVersion: sourceVersion,
      rawDataSets: rawDataSets,
      rawTable: rawTable,
      table: table,
    );
  }

  /// 针对结构稳定且无变换/展开的 Mark 执行区间增量数据帧构建
  ///
  /// 仅重新编码并构造 [ranges] 内的 [DataRow] 与 [Datum]，非脏区间直接复用
  /// [oldFrame] 中已完成缩放属性填充的 [Datum]，保证数据帧完整性并将复杂度降为 O(k)
  static DataFramePatchResult? tryPatchRanges<D>(
    Context context,
    Mark<D> mark,
    int markIndex,
    DataFrame oldFrame,
    List<IntRange> ranges,
  ) {
    if (ranges.isEmpty || mark.transforms.isNotEmpty) {
      return null;
    }
    if (context.compositionRuntime.markCoordMap[mark] is Radar) {
      return null;
    }

    final sourceVersion = mark.dataProvider.version;
    final List<D> rawDataSets = mark.dataProvider.value;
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

    final (:encoderMap, :allDimSet) = _resolveEncoders<D>(mark);
    final nextRows = List<DataRow>.from(oldFrame.rowDatas);
    final nextDatums = List<Datum>.from(oldFrame.datumList);
    final oldRangeDatums = <Datum>[];
    final newRangeDatums = <Datum>[];

    for (final range in ranges) {
      final start = range.start.clamp(0, length);
      final end = range.end.clamp(0, length);
      for (var i = start; i < end; i++) {
        final dr = _encodeRow<D>(rawDataSets[i], i, allDimSet, encoderMap);
        dr.freeze();
        final datum = Datum(_buildMarkId<D>(dr, mark), mark: mark, markIndex: markIndex, rowData: dr, index: i);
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

  static ({Map<Dim, Encoder<D>> encoderMap, Set<Dim> allDimSet}) _resolveEncoders<D>(Mark<D> mark) {
    final encoderMap = <Dim, Encoder<D>>{};
    for (final encode in mark.encoders) {
      encoderMap[encode.dim] = encode;
    }
    final allDimSet = <Dim>{...encoderMap.keys};
    for (final transform in mark.transforms) {
      final sets = transform.dataDimSets;
      if (sets.isNotEmpty) {
        allDimSet.addAll(sets);
      }
    }

    // Map 数据可以按维度名称直接读取缺失字段，强类型数据必须提供对应 Encoder
    if (mark is! Mark<Map<String, dynamic>>) {
      final notAddDims = <Dim>{};
      for (final dim in allDimSet) {
        if (!encoderMap.containsKey(dim)) {
          notAddDims.add(dim);
        }
      }
      if (notAddDims.isNotEmpty) {
        final buffer = StringBuffer("${mark.runtimeType} 缺少相关Encoder,详细如下:\n");
        buffer.write("  ${notAddDims.join()}\n");
        throw IllegalArgumentException(buffer.toString());
      }
    }
    return (encoderMap: encoderMap, allDimSet: allDimSet);
  }

  static DataRow _encodeRow<D>(D data, int index, Set<Dim> allDimSet, Map<Dim, Encoder<D>> encoderMap) {
    final dr = DataRow.of(rawData: data, index: index);
    for (final dim in allDimSet) {
      final encoder = encoderMap[dim];
      if (encoder != null) {
        dr.set(dim, encoder.encode(data, index));
      } else if (data is Map) {
        dr.set(dim, data[dim.name]);
      }
    }
    return dr;
  }

  static Future<DataFrame> _finishBuildAsync<D>({
    required Context context,
    required Mark<D> mark,
    required int markIndex,
    required int sourceVersion,
    required List<D> rawDataSets,
    required List<DataRow> rawTable,
    required Future<List<DataRow>> pendingTable,
    required List<MarkTransform> transforms,
    required int nextTransformIndex,
  }) async {
    var table = await pendingTable;
    for (var i = nextTransformIndex; i < transforms.length; i++) {
      table = await transforms[i].onPreBuild(context, mark, table);
    }
    return _finalizeFrame<D>(
      context: context,
      mark: mark,
      markIndex: markIndex,
      sourceVersion: sourceVersion,
      rawDataSets: rawDataSets,
      rawTable: rawTable,
      table: table,
    );
  }

  static DataFrame _finalizeFrame<D>({
    required Context context,
    required Mark<D> mark,
    required int markIndex,
    required int sourceVersion,
    required List<D> rawDataSets,
    required List<DataRow> rawTable,
    required List<DataRow> table,
  }) {
    // Radar 需要将一条逻辑数据展开到多个雷达轴
    // 展开必须发生在 Transform 之后和 Datum 构建之前
    var finalTable = table;
    final coord = context.compositionRuntime.markCoordMap[mark];
    if (coord is Radar) {
      finalTable = coord.expandRows(finalTable);
    }

    // DataRow 进入 Datum 后不再允许修改
    // 后续缩放和样式结果会写入 Datum 而不是回写 DataRow
    final datumList = List<Datum>.generate(finalTable.length, (index) {
      final row = finalTable[index];
      row.freeze();
      return Datum(_buildMarkId<D>(row, mark), mark: mark, markIndex: markIndex, rowData: row, index: index);
    }, growable: false);

    return DataFrame(
      mark: mark,
      providerRawDatas: rawDataSets,
      beforeAdjustRowDatas: rawTable,
      rowDatas: finalTable,
      datumList: datumList,
      version: sourceVersion,
    );
  }

  /// 按优先级生成用于数据Diff 和布局动画的 Datum ID
  ///
  /// 优先使用 animationKey 其次使用 DataProvider 提供的业务 ID
  /// 两者都不存在时使用编码后字段生成确定性 ID
  static String _buildMarkId<D>(DataRow row, Mark<D> mark) {
    final animationKey = row[Dim.animationKey];
    if (animationKey != null) {
      return "${mark.runtimeType}:Mark:${IdUtil.idOf(animationKey)}";
    }
    final rawData = row.rawData.firstOrNull;
    if (rawData != null) {
      final id = mark.dataProvider.tryBuildId(rawData);
      if (id != null) {
        return "${mark.runtimeType}:Mark:$id";
      }
    }
    final parts = <String>[];
    final keys = row.keys.toList()..sort();
    for (final key in keys) {
      parts.add(IdUtil.idOf(row[key]));
    }
    return "${mark.runtimeType}:Mark:${parts.join("\$")}";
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
