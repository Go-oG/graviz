import 'package:graviz/graviz.dart' show Palette;

import 'd3_chord.dart';

// 从本地资源读取 Flare 软件包导入计数，保留同包内的依赖
Future<D3ChordData> loadFlareDependencies() => D3ChordData.loadLinks(
  'assets/data/networks/flare_dependencies.csv',
  sortNames: true,
  colors: (count) => [for (var i = 0; i < count; i++) Palette.interpolateRainbow(i / (count - 1))],
);
