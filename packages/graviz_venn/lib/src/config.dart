import 'venn_layout.dart';
import 'model.dart';

///   maxIterations: 最大迭代次数（默认 `x0.length * 200`）,
///   nonZeroDelta: 非零分量的初始扰动系数（默认 1.05）,
///   zeroDelta: 零分量的初始扰动值（默认 0.001）,
///   minErrorDelta: 函数值收敛阈值（默认 1e-6）,
///   minTolerance: 参数变化收敛阈值（默认 1e-5）,
///   rho: 反射系数（默认 1）,
///   chi: 扩展系数（默认 2）,
///   psi: 收缩系数（默认 -0.5）,
///   sigma: 缩减系数（默认 0.5）,
///   history: 是否记录迭代历史（数组，可选）
final class VennConfig {
  final int maxIterations;
  final int restarts;
  final double nonZeroDelta;
  final double zeroDelta;
  final double minErrorDelta;
  final double minTolerance;
  final double rho;
  final double chi;
  final double psi;
  final double sigma;
  final double tolerance;
  final Map<String, VennCircle> Function(List<VennData> areas)? initialLayout;
  final double Function(Map<String, VennCircle> sets, List<VennData> overlaps)?
  lossFunction;

  VennConfig({
    this.maxIterations = 500,
    this.restarts = 10,
    this.initialLayout,
    this.lossFunction,
    this.nonZeroDelta = 1.05,
    this.zeroDelta = 0.001,
    this.minErrorDelta = 1e-6,
    this.minTolerance = 1e-5,
    this.rho = 1,
    this.chi = 2,
    this.psi = -0.5,
    this.sigma = 0.5,
    this.tolerance = 1e-10,
  });

  List<Map<String, dynamic>>? history;

  VennConfig copy({
    int? maxIterations,
    int? restarts,
    double? nonZeroDelta,
    double? zeroDelta,
    double? minErrorDelta,
    double? minTolerance,
    double? rho,
    double? chi,
    double? psi,
    double? sigma,
    double? tolerance,
    Map<String, VennCircle> Function(List<VennData> areas)? initialLayout,
    double Function(Map<String, VennCircle> sets, List<VennData> overlaps)?
    lossFunction,
  }) {
    return VennConfig(
      maxIterations: maxIterations ?? this.maxIterations,
      restarts: restarts ?? this.restarts,
      nonZeroDelta: nonZeroDelta ?? this.nonZeroDelta,
      zeroDelta: zeroDelta ?? this.zeroDelta,
      minErrorDelta: minErrorDelta ?? this.minErrorDelta,
      minTolerance: minTolerance ?? this.minTolerance,
      rho: rho ?? this.rho,
      chi: chi ?? this.chi,
      psi: psi ?? this.psi,
      sigma: sigma ?? this.sigma,
      tolerance: tolerance ?? this.tolerance,
      initialLayout: initialLayout ?? this.initialLayout,
      lossFunction: lossFunction ?? this.lossFunction,
    );
  }
}
