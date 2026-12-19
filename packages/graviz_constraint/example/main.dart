import 'package:flutter/widgets.dart';
import 'package:graviz_constraint/graviz_constraint.dart' as c;

void main() {
  const hub = '项目';
  const teams = ['设计', '开发', '运营', '发布', '测试', '策划'];

  // 中心节点固定在父容器正中，六个团队按相同的角度间隔环绕它
  final panel = c.ConstraintPanel(
    parentWidthMode: c.SizeMode.fixed,
    parentHeightMode: c.SizeMode.fixed,
    constraintSet: c.ConstraintSet({
      hub: (node) => node.size(106, 86).center(),
      for (final (index, team) in teams.indexed)
        team: (node) =>
            node.size(90, 70).circularTo(hub, radius: 162, angle: index * 60.0),
    }),
    children: [
      for (final name in [hub, ...teams])
        c.ConstraintChild(
          id: name,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: name == hub
                  ? const Color(0xFF203557)
                  : const Color(0xFF4265D7),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: Text(
                name,
                style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 20),
              ),
            ),
          ),
        ),
    ],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: FittedBox(
              child: SizedBox(width: 520, height: 440, child: panel),
            ),
          ),
        ),
      ),
    ),
  );
}
