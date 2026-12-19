## Unreleased

* 节点连线布局按生长方向和节点尺寸选择默认曲线或折线。缩进树支持 `cornerRadius`，设为 0 可使用直角。显式设置的 `lineStyle` 仍然优先。

### 修复与性能

* 统一平铺树的数字和字符串标识，保留复制图表时的连线与叶节点配置。HTTP 请求失败时向调用方抛出异常。
* 避免共享树的排序副作用，隔离 Resquare 行缓存，修复 Pack 退化圆、下钻竞态、旧边残留及图片缓存释放问题。
* 树布局共用迭代式 Buchheim 算法与分支分组逻辑，支持深树、折叠和可见深度限制。Pack 支持下钻。
* 增加按展开范围创建图元的 `VisibleTreeDataProvider`、悬停高亮叠加层、树图专用连线与节点预设。
* 大型静态树按前序分组构建空间索引，在缩放时复用主索引。关闭动画且无需标签和布局后处理时，跳过动画差异计算。详见[性能基准](benchmark/RESULTS.md)。

### 迁移提示

* 新代码可使用 `TidyTreeLayout`、`ClusterLayout` 和 `SunburstLayout`。保留原有布局类和 `TreeD3Layout.skipTidy`。
* `TidyLayout` 优先使用 `sizeFun`、`levelGap` 和 `nodeGap`。兼容旧参数 `nodeSizeFun`、`parentChildMargin` 和 `peerMargin`。
* 移除 `rootInCenter`、`optShowNode`、`usePolar` 和 `TidyLayoutType.basic`。分层布局可改用 `TidyLayoutType.layeredTidy`。
* 包入口不再公开 Tidy 内核、包围圆算法辅助类、`TreeInnerNode`、`SunburstData`、`DynamicHierarchicalLayout` 及未使用的布局转换函数。
* `JsonTreeDataProvider.buildTree()` 可异步返回。直接调用时使用 `await`，需要同步解析时可以调用 `treeFromJson`。
* 大图采用默认关系高亮样式时，设置 `overlayThreshold: null` 可恢复逐图元的高亮状态更新。

## 0.0.1

* 提供树图、矩形树图、旭日图、分区图和圆形打包布局。
