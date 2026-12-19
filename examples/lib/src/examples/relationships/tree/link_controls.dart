import 'package:graviz_tree/graviz_tree.dart';
import 'package:material_ui/material_ui.dart';

import 'controls.dart';

/// 从布局的默认连线读取初始值。仅在用户修改连线时提供覆盖样式。
class LinkControls {
  final TreeLinkStyle defaults;
  late TreeLink link = defaults.link;
  late TreeElbow elbow = defaults.elbow;
  late double radius = defaults.cornerRadius;
  late double curvature = defaults.curvature;
  late double split = defaults.splitRatio;
  late double offset = defaults.arcOffset;
  late double width = defaults.startWidth;

  LinkControls(this.defaults);

  TreeLinkStyle get style {
    if (link == defaults.link &&
        elbow == defaults.elbow &&
        radius == defaults.cornerRadius &&
        curvature == defaults.curvature &&
        split == defaults.splitRatio &&
        offset == defaults.arcOffset &&
        width == defaults.startWidth) {
      return defaults;
    }
    return TreeLinkStyle(
      link,
      anchor: switch (link) {
        TreeLink.straight || TreeLink.quadratic => EdgeAnchorMode.boundaryClip,
        _ => defaults.anchor,
      },
      simplifyStraight: defaults.simplifyStraight,
      elbow: elbow,
      cornerRadius: radius,
      curvature: curvature,
      splitRatio: split,
      arcOffset: offset,
      startWidth: width,
    );
  }

  List<Widget> controls(void Function(VoidCallback) change) {
    final radial = defaults.link == TreeLink.radialCubic;
    return [
      section('连线'),
      choice('连线样式', link, {
        if (defaults.link == TreeLink.fishbone) TreeLink.fishbone: '鱼骨线',
        if (radial) ...{
          TreeLink.radialCubic: '径向贝塞尔',
          TreeLink.radialElbow: '圆弧折线',
        } else ...{
          TreeLink.cubic: '贝塞尔曲线',
          TreeLink.elbow: '折线',
          TreeLink.tapered: '渐细曲线',
        },
        TreeLink.quadratic: '二次曲线',
        TreeLink.straight: '直线',
      }, (v) => change(() => link = v)),
      if (link == TreeLink.elbow || link == TreeLink.fishbone) ...[
        slider('圆角半径', radius, (v) => change(() => radius = v), max: 36),
        if (link == TreeLink.elbow)
          choice('拐点位置', elbow, const {
            TreeElbow.before: '起点侧',
            TreeElbow.mid: '中间',
            TreeElbow.after: '终点侧',
          }, (v) => change(() => elbow = v)),
        if (elbow == TreeElbow.mid || link == TreeLink.fishbone)
          slider(
            '分段比例',
            split,
            (v) => change(() => split = v),
            min: .05,
            max: .95,
            unit: '',
            digits: 2,
          ),
      ],
      if (link == TreeLink.cubic || link == TreeLink.radialCubic || link == TreeLink.tapered)
        slider('曲率', curvature, (v) => change(() => curvature = v), max: 1, unit: '', digits: 2),
      if (link == TreeLink.tapered)
        slider('起点宽度', width, (v) => change(() => width = v), min: 2, max: 18),
      if (link == TreeLink.quadratic)
        slider('弧线偏移', offset, (v) => change(() => offset = v), min: -80, max: 80),
    ];
  }
}
