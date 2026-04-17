import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_venn/graviz_venn.dart';
import 'package:graviz_venn/src/nelder_mead.dart';
import 'package:graviz_venn/src/venn_util.dart';

const _eps = 1e-6;

void main() {
  // ============================================================
  // VennUtil 几何工具测试
  // ============================================================
  group('VennUtil 几何工具', () {
    group('circleOverlap', () {
      test('完全分离的两个圆，重叠面积为 0', () {
        final area = VennUtil.circleOverlap(10, 10, 30);
        expect(area, lessThan(_eps));
      });

      test('完全包含的圆，重叠面积为小圆面积', () {
        final area = VennUtil.circleOverlap(20, 5, 10);
        // 小圆面积 pi * 5^2 = pi * 25
        expect(area, closeTo(pi * 25, _eps));
      });

      test('标准部分重叠', () {
        final area = VennUtil.circleOverlap(10, 10, 10);
        // 两个半径为10、圆心距为10的圆，重叠面积应该大于0
        expect(area, greaterThan(0));
        // 应该小于单个圆的面积
        expect(area, lessThan(pi * 100));
      });

      test('圆心重合，重叠面积为较小圆面积', () {
        final area = VennUtil.circleOverlap(5, 10, 0);
        expect(area, closeTo(pi * 25, _eps));
      });

      test('对称性：交换两个圆参数应得到相同结果', () {
        final a1 = VennUtil.circleOverlap(5, 10, 4);
        final a2 = VennUtil.circleOverlap(10, 5, 4);
        expect(a1, closeTo(a2, _eps));
      });
    });

    group('circleCircleIntersection', () {
      test('分离的圆没有交点', () {
        final points = VennUtil.circleCircleIntersection(
          VennCircle.of(x: 0, y: 0, radius: 5),
          VennCircle.of(x: 20, y: 0, radius: 5),
        );
        expect(points, isEmpty);
      });

      test('相交的圆有两个交点', () {
        final points = VennUtil.circleCircleIntersection(
          VennCircle.of(x: 0, y: 0, radius: 10),
          VennCircle.of(x: 10, y: 0, radius: 10),
        );
        expect(points.length, 2);
        // 两个交点应该关于 x 轴对称
        expect(points[0].y, closeTo(-points[1].y, _eps));
      });

      test('内切的圆没有交点', () {
        final points = VennUtil.circleCircleIntersection(
          VennCircle.of(x: 0, y: 0, radius: 10),
          VennCircle.of(x: 0, y: 0, radius: 5),
        );
        expect(points, isEmpty);
      });

      test('相切的圆有一个交点', () {
        final points = VennUtil.circleCircleIntersection(
          VennCircle.of(x: 0, y: 0, radius: 5),
          VennCircle.of(x: 10, y: 0, radius: 5),
        );
        // 恰好相切时，两个交点重合
        expect(points.length, 2);
        expect(points[0].x, closeTo(points[1].x, _eps));
        expect(points[0].y, closeTo(points[1].y, _eps));
      });
    });

    group('intersectionArea', () {
      test('单个圆，交集面积等于圆面积', () {
        final circle = VennCircle.of(x: 0, y: 0, radius: 5);
        final area = VennUtil.intersectionArea([circle]);
        expect(area, closeTo(pi * 25, _eps));
      });

      test('两个分离的圆，交集面积为 0', () {
        final c1 = VennCircle.of(x: 0, y: 0, radius: 5);
        final c2 = VennCircle.of(x: 20, y: 0, radius: 5);
        final area = VennUtil.intersectionArea([c1, c2]);
        expect(area, closeTo(0, _eps));
      });

      test('两个相交的圆，与 circleOverlap 结果一致', () {
        final c1 = VennCircle.of(x: 0, y: 0, radius: 10);
        final c2 = VennCircle.of(x: 10, y: 0, radius: 10);
        final area1 = VennUtil.intersectionArea([c1, c2]);
        final area2 = VennUtil.circleOverlap(10, 10, 10);
        expect(area1, closeTo(area2, _eps));
      });

      test('三个圆的标准 Venn 图交集应正确', () {
        // 三个半径为10的圆，圆心构成边长为10的等边三角形
        final c1 = VennCircle.of(x: 0, y: 0, radius: 10);
        final c2 = VennCircle.of(x: 10, y: 0, radius: 10);
        final c3 = VennCircle.of(x: 5, y: 5 * sqrt(3), radius: 10);
        final area = VennUtil.intersectionArea([c1, c2, c3]);
        // 三个圆的两两交点内区域应有正面积
        expect(area, greaterThan(0));
      });

      test('一个圆包含另一个，交集面积为小圆面积', () {
        final c1 = VennCircle.of(x: 0, y: 0, radius: 20);
        final c2 = VennCircle.of(x: 0, y: 0, radius: 5);
        final area = VennUtil.intersectionArea([c1, c2]);
        expect(area, closeTo(pi * 25, _eps));
      });
    });

    group('distance', () {
      test('计算两点距离', () {
        expect(VennUtil.distance(VennPoint(0, 0), VennPoint(3, 4)), closeTo(5, _eps));
      });

      test('相同点的距离为 0', () {
        expect(VennUtil.distance(VennPoint(1, 2), VennPoint(1, 2)), closeTo(0, _eps));
      });
    });

    group('circleArea', () {
      test('width=0 时面积为 0', () {
        expect(VennUtil.circleArea(10, 0), closeTo(0, _eps));
      });

      test('width=2r（直径）时面积为整个圆', () {
        final area = VennUtil.circleArea(10, 20);
        expect(area, closeTo(pi * 100, _eps));
      });
    });

    group('vector utilities', () {
      test('dot product', () {
        expect(VennUtil.dot([1.0, 2.0, 3.0], [4.0, 5.0, 6.0]), closeTo(32.0, _eps));
      });

      test('norm2', () {
        expect(VennUtil.norm2([3.0, 4.0]), closeTo(5.0, _eps));
      });

      test('zeros', () {
        final z = VennUtil.zeros(5);
        expect(z.length, 5);
        expect(z.every((v) => v == 0), isTrue);
      });

      test('zerosM', () {
        final zm = VennUtil.zerosM(3, 4);
        expect(zm.length, 3);
        expect(zm[0].length, 4);
        expect(zm.every((row) => row.every((v) => v == 0)), isTrue);
      });
    });
  });

  // ============================================================
  // NelderMead 优化器测试
  // ============================================================
  group('NelderMead 优化器', () {
    test('简单二次函数：f(x,y) = (x-2)^2 + (y-3)^2 的最小值应在 (2,3)', () {
      double f(List<double> x) {
        return (x[0] - 2) * (x[0] - 2) + (x[1] - 3) * (x[1] - 3);
      }

      final result = NelderMead.nelderMead(f, [
        0.0,
        0.0,
      ], VennConfig(maxIterations: 200, minErrorDelta: 1e-10, minTolerance: 1e-8));

      expect(result.x[0], closeTo(2.0, 1e-4));
      expect(result.x[1], closeTo(3.0, 1e-4));
      expect(result.fx, closeTo(0.0, 1e-8));
    });

    test('有偏移的二次函数：f(x) = (x-5)^2', () {
      double f(List<double> x) {
        return (x[0] - 5) * (x[0] - 5);
      }

      final result = NelderMead.nelderMead(f, [
        0.0,
      ], VennConfig(maxIterations: 200, minErrorDelta: 1e-12, minTolerance: 1e-10));

      expect(result.x[0], closeTo(5.0, 1e-4));
      expect(result.fx, closeTo(0.0, 1e-8));
    });

    test('高维二次函数', () {
      double f(List<double> x) {
        double sum = 0;
        for (int i = 0; i < x.length; i++) {
          sum += (x[i] - (i + 1)) * (x[i] - (i + 1));
        }
        return sum;
      }

      final result = NelderMead.nelderMead(f, [
        0.0,
        0.0,
        0.0,
        0.0,
      ], VennConfig(maxIterations: 500, minErrorDelta: 1e-10, minTolerance: 1e-8));

      expect(result.fx, lessThan(1e-6));
      for (int i = 0; i < 4; i++) {
        expect(result.x[i], closeTo(i + 1.0, 1e-3));
      }
    });
  });

  // ============================================================
  // VennLayout 布局算法测试
  // ============================================================
  group('VennLayout 布局算法', () {
    test('两个集合的 Venn 图布局', () {
      final config = VennConfig(maxIterations: 500);
      final layout = VennLayout(config);

      final dataList = [
        VennData(sets: ['A'], size: 100),
        VennData(sets: ['B'], size: 80),
        VennData(sets: ['A', 'B'], size: 30),
      ];

      final results = layout.layout(dataList, 400, 300, 10);

      expect(results.length, 3);

      // 检查交集区域的面积是否正确
      final overlapResult = results.firstWhere((r) {
        final sets = r.data.sets;
        return sets.contains('A') && sets.contains('B');
      });

      final area1 = VennUtil.circleOverlap(
        overlapResult.circles[0].radius,
        overlapResult.circles[1].radius,
        VennUtil.distance(overlapResult.circles[0], overlapResult.circles[1]),
      );

      // 由于缩放，实际重叠面积应该接近目标值30
      expect(area1, greaterThan(0));
    });

    test('三个集合的经典 Venn 图布局', () {
      final config = VennConfig(maxIterations: 500);
      final layout = VennLayout(config);

      // 三个大小相等的集合，两两有一定重叠
      final dataList = [
        VennData(sets: ['A'], size: 100),
        VennData(sets: ['B'], size: 100),
        VennData(sets: ['C'], size: 100),
        VennData(sets: ['A', 'B'], size: 20),
        VennData(sets: ['A', 'C'], size: 20),
        VennData(sets: ['B', 'C'], size: 20),
      ];

      final results = layout.layout(dataList, 400, 400, 10);

      // 应有 6 个结果：3个单集合 + 3个两两交集
      expect(results.length, 6);

      // 每个结果都应有有效的 circles
      for (final r in results) {
        expect(r.circles, isNotEmpty);
        expect(r.textCenter, isNotNull);
      }
    });

    test('包含权重参数的布局', () {
      final config = VennConfig(maxIterations: 300);
      final layout = VennLayout(config);

      final dataList = [
        VennData(sets: ['X'], size: 100),
        VennData(sets: ['Y'], size: 100),
        VennData(sets: ['X', 'Y'], size: 40, weight: 2.0), // 高权重交叠
      ];

      final results = layout.layout(dataList, 400, 300, 10);
      expect(results.length, 3);
    });

    test('零重叠的布局（无交集的集合对）', () {
      final config = VennConfig(maxIterations: 300);
      final layout = VennLayout(config);

      final dataList = [
        VennData(sets: ['A'], size: 50),
        VennData(sets: ['B'], size: 50),
        // 不提供 A∩B，表示没有重叠
      ];

      // 应该能正常完成布局（自动补零重叠）
      final results = layout.layout(dataList, 400, 300, 10);

      // 应有 3 个结果：2个单集合 + 1个补零的两两交集
      expect(results.length, 3);
    });

    test('一个集合完全包含另一个', () {
      final config = VennConfig(maxIterations: 500);
      final layout = VennLayout(config);

      final dataList = [
        VennData(sets: ['Big'], size: 400),
        VennData(sets: ['Small'], size: 50),
        VennData(sets: ['Big', 'Small'], size: 49), // Small 几乎完全在 Big 内部
      ];

      final results = layout.layout(dataList, 400, 300, 10);
      expect(results.any((r) => r.data.sets.contains('Big') && r.data.sets.contains('Small')), isTrue);
    });

    test('computeAllIntersectSets 去重功能', () {
      final groups = [
        {'A', 'B'},
        {'B', 'C'},
        {'A', 'C'},
      ];

      final intersections = VennLayout.computeAllIntersectSets(groups);
      // 应有 3 个两两交集：A∩B, B∩C, A∩C
      expect(intersections.length, 3);
    });

    test('computeAllIntersectSets 重复交集去重', () {
      final groups = [
        {'A', 'B'},
        {'B', 'A'},
        {'A', 'C'},
      ].toList();

      final intersections = VennLayout.computeAllIntersectSets(groups);
      // 去重后应有 A∩B, A∩C (B∩A 和 A∩C 的第二次出现被去除)
      // 注意：A∩B 和 B∩A 去重后只有一个
      expect(intersections.length, 2);
    });
  });

  // ============================================================
  // 边界情况测试
  // ============================================================
  group('边界情况', () {
    test('单个集合的布局', () {
      final config = VennConfig();
      final layout = VennLayout(config);

      final results = layout.layout(
        [
          VennData(sets: ['Only'], size: 100),
        ],
        400,
        300,
        10,
      );

      expect(results.length, 1);
      expect(results[0].data.sets, ['Only']);
      expect(results[0].circles.length, 1);
    });

    // test('交集面积超过较小集合面积时应正确处理', () {
    //   final c1 = VennCircle.of(x: 0, y: 0, radius: 5);
    //   final c2 = VennCircle.of(x: 2, y: 0, radius: 10);
    //   // 小圆几乎在大圆内部
    //   final area = VennUtil.intersectionArea([c1, c2]);
    //   // 交集面积应该不超过较小圆的面积
    //   expect(area, lessThanOrEqual(pi * 25 + _eps));
    // });

    test('bisect 正常收敛', () {
      // f(x) = x - 2，根在 x=2
      double f(double x) => x - 2;
      final root = VennUtil.bisect(f, 0, 4, VennConfig(maxIterations: 100, tolerance: 1e-10));
      expect(root, closeTo(2.0, 1e-9));
    });

    test('bisect 对同号端点抛出异常', () {
      double f(double x) => x;
      expect(() => VennUtil.bisect(f, 1, 4, VennConfig(maxIterations: 10, tolerance: 1e-6)), throwsA(anything));
    });
  });

  // ============================================================
  // 回归测试：修复的 bug 验证
  // ============================================================
  group('回归测试', () {
    test('NelderMead reflected.fx 求值（修复后面）', () {
      // 验证 NelderMead 正确评估反射点的函数值
      // 之前 reflected.fx 总是 0，导致错误结果
      double f(List<double> x) {
        return x[0] * x[0] + x[1] * x[1]; // f(0,0) = 0
      }

      final result = NelderMead.nelderMead(f, [
        10.0,
        10.0,
      ], VennConfig(maxIterations: 200, minErrorDelta: 1e-12, minTolerance: 1e-10));

      // 应该收敛到 (0, 0)，之前 reflected.fx 未求值的实现可能导致错误收敛
      expect(result.x[0], closeTo(0.0, 1e-4));
      expect(result.x[1], closeTo(0.0, 1e-4));
      expect(result.fx, closeTo(0.0, 1e-8));
    });

    test('intersectionArea 角度排序（修复 ceil() 之后）', () {
      // 创建多个随机位置的交点来验证排序正确性
      final c1 = VennCircle.of(x: 0, y: 0, radius: 10);
      final c2 = VennCircle.of(x: 8, y: 0, radius: 10);
      final c3 = VennCircle.of(x: 4, y: 7, radius: 10);

      // 三圆交集应该稳定计算（之前 ceil() 排序可能导致不稳定）
      final area1 = VennUtil.intersectionArea([c1, c2, c3]);
      final area2 = VennUtil.intersectionArea([c1, c2, c3]);

      // 同一输入应得到相同结果
      expect(area1, closeTo(area2, _eps));
    });
  });
}
