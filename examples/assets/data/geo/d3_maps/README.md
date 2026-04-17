# D3 地图示例数据

以下原始附件下载自对应 Observable notebook，文件名和内容保持不变。具体附件 URL 记录在 `sources.json` 中。

| 示例 | 原始数据 |
| --- | --- |
| [世界健康预期寿命地图](https://observablehq.com/@d3/world-choropleth/2) | `countries-50m.json`、`hale.csv`，WHO 2016 年健康预期寿命 |
| [美国县级失业率地图](https://observablehq.com/@d3/choropleth/2) | `counties-albers-10m.json`、`unemployment-x.csv`，2016 年 8 月失业率 |
| [GeoTIFF 等值线地图](https://observablehq.com/@d3/geotiff-contours-ii) | `sfctmp.tiff`，720 × 361 的原始栅格 |
| [美国人口气泡地图](https://observablehq.com/@d3/bubble-map/2) | 共用 `counties-albers-10m.json`，另用 `population.json` 中的 2016 年县级人口估计 |

`sfctmp-contours.geojson` 是从原始 TIFF 生成的派生资源，供 Flutter 离线绘制。它保留原例默认的 15 个阈值、原始数值、经度旋转、环绕方向和日期变更线拼接，不进行几何简化或额外的单位转换。

在 examples 目录下可重新生成：

```sh
npm install --prefix /tmp/graviz-d3-geo-tools --no-audit --no-fund d3@7.9.2 d3-geo-projection@4.0.0 geotiff@2.0.7
node tool/generate_geotiff_contours.mjs /tmp/graviz-d3-geo-tools
```

生成工具只在更新数据时需要 Node.js，Flutter 示例本身仅加载 assets 中的本地资源。
