import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

/// 从打包资源读取示例数据，沿用图表库的 JSON 和 CSV 解析及数据变换
class AssetDataProvider extends DataProvider<Map<String, Object?>> {
  final String asset;
  final bool? useJson;
  final String delimiter;
  final String arrayItemKey;

  AssetDataProvider({
    required this.asset,
    this.useJson,
    this.delimiter = ',',
    this.arrayItemKey = 'key',
    super.idGetter,
    super.transform,
    super.syncEvent,
    super.mergeDuration,
  });

  Future<String> fetchData() => rootBundle.loadString(asset);

  @override
  Future<List<Map<String, Object?>>> onBuildDataTable() async {
    final data = await fetchData();
    if (data.isEmpty) return const [];
    final jsonPayload = useJson ?? looksLikeJsonString(data);
    if (jsonPayload) {
      return JsonDataProvider(data, arrayItemKey: arrayItemKey).onBuildDataTable();
    }
    return CSVDataProvider(data, delimiter: delimiter).onBuildDataTable();
  }
}

AssetDataProvider assetData(String asset, {List<DataTransform<Map<String, Object?>>>? transform}) =>
    AssetDataProvider(asset: asset, transform: transform ?? const []);
