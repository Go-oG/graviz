这三个示例使用 D3 Observable 笔记本的原始附件，运行时从本地资源读取。

| 文件 | 原始示例 | 内容 |
| --- | --- | --- |
| miserables.json | https://observablehq.com/@d3/force-directed-graph/2 | 77 个《悲惨世界》人物节点，254 条共现关系 |
| disjoint_graph.json | https://observablehq.com/@d3/disjoint-force-directed-graph/2 | 336 个节点，275 条关系，保留全部 83 个独立子图 |
| mobile_patent_suits.csv | https://observablehq.com/@d3/mobile-patent-suits | 约 2011 年的 20 家公司及 28 条移动通信行业关系，数据来自 Thomson Reuters |

专利诉讼数据中的 source 为关系发起方，target 为目标方；licensing 表示许可，suit 表示诉讼，resolved 表示已解决。
这些文件保留原始字段和行顺序。布局按节点分组或关系类型首次出现的顺序分配 D3 Category10 颜色。
