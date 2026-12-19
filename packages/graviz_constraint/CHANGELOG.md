## Unreleased

* 新增 MotionLayout、MotionScene 和 MotionController，支持约束集自动过渡、命名状态、进度控制、反放和中断接续。
* 支持中间约束集、相对位置及变换属性关键帧，提供独立时间轴采样和 Graviz 普通 Mark、关系图动画适配器。
* 在 `examples` 模块提供独立的 MotionLayout 三状态切换示例和交互测试。
* 新增 Flow 自动换行和网格对齐、Group 可见性控制及 Placeholder 内容定位。
* 新增 ConstraintSet、ConstraintHelper、按锚点或轴清除约束的 API。
* 新增 ConstraintPanel 与 ConstraintChild，支持 Flutter 组件测量、文本复测和基线对齐。
* 支持按轴决定节点是否参与包裹，修正 matchParent 在紧约束、包裹容器与过大边距下的尺寸。
* 普通 Mark 和关系图共用辅助对象解析，隐藏节点时同步过滤关联边。

## 0.0.1

* 提供基于 Cassowary 的约束求解、Graviz 布局适配和父容器测量。
