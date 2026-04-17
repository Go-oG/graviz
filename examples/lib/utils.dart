/// 响应式布局断点常量
class Breakpoints {
  Breakpoints._();

  /// 移动端断点 (<=600): 单列，紧凑间距
  static const double mobile = 600;

  /// 平板端断点 (<=840): 双列
  static const double tablet = 840;

  /// 桌面端断点 (<=1100): 三列
  static const double desktop = 1100;

  /// 宽屏断点 (>1100): 四列
  static const double wide = 1400;
}

/// 根据容器宽度计算画廊网格列数
int columnCount(double width) {
  if (width < 520) return 1;
  if (width < 780) return 2;
  if (width < 1100) return 3;
  return 4;
}

/// 判断当前是否为紧凑布局（移动端 + 平板）
bool isCompact(double width) => width < Breakpoints.tablet;

/// 判断当前是否为移动端
bool isMobile(double width) => width < Breakpoints.mobile;
