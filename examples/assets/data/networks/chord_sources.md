弦图数据从原示例迁入本地资源，运行时由 Graviz 图表读取。

| 文件 | 来源 | 数据含义 |
| --- | --- | --- |
| chord_brands.json | https://observablehq.com/@d3/chord-diagram | 手机品牌迁移比例，行表示当前品牌，列表示上一部手机品牌，总和为 1 |
| chord_hair.json | https://observablehq.com/@d3/chord-diagram/2 | Circos 发色关系矩阵，两端分别保留独立权重，总和为 100000 |
| chord_debt.csv | https://observablehq.com/@d3/directed-chord-diagram/2 | source 欠 target 的债务金额，单位为十亿美元 |
| flare_dependencies.csv | https://observablehq.com/@d3/chord-dependency-diagram/2 | source 导入 target 的次数，包含包内自依赖，共 764 次 |

层级边捆绑的类级导入数据位于 `assets/data/hierarchy/tree/flare_imports.json`，共 220 个类和 764 条导入关系。
D3 弦带路径的许可证见同目录的 `LICENSE-D3-chord.txt`。
