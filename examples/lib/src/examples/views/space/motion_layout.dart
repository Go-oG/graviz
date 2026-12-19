import 'package:graviz/graviz.dart' show AxisDir;
import 'package:graviz_constraint/graviz_constraint.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

// 在 examples 目录运行 flutter run -t lib/src/examples/views/space/motion_layout.dart
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(body: SafeArea(child: _SceneDemo())),
  ),
);

final motionLayoutExample = ExampleItem.of(
  'MotionLayout 过渡动画',
  'assets/previews/views/space/motion_layout.png',
  sourceCode: exampleSources['views/space/motion_layout.dart']!,
  builder: (_) => const _SceneDemo(),
);

class _SceneDemo extends StatefulWidget {
  const _SceneDemo();

  @override
  State<_SceneDemo> createState() => _SceneDemoState();
}

class _SceneDemoState extends State<_SceneDemo> with SingleTickerProviderStateMixin {
  static const _colors = {'A': Color(0xff3455af), 'B': Color(0xff00796b), 'C': Color(0xffa5442c)};
  static const _blue = Color(0xff3455af);
  static const _ink = Color(0xff182853);
  late final MotionController _controller;
  late final MotionScene _scene;

  ConstraintSet _flow(AxisDir axis) => ConstraintSet(
    {'items': (node) => node.center()},
    helpers: [
      ConstraintHelper(
        'items',
        FlowConstraint(
          nodes: _colors.keys.toList(),
          axis: axis,
          horizontalGap: 16,
          verticalGap: 16,
        ),
      ),
    ],
  );

  @override
  void initState() {
    super.initState();
    final row = _flow(AxisDir.horizontal);
    final column = _flow(AxisDir.vertical);
    final orbit = ConstraintSet({
      'A': (n) => n.circularTo(constraintParent, radius: 80, angle: 0),
      'B': (n) => n.circularTo(constraintParent, radius: 80, angle: 120),
      'C': (n) => n.circularTo(constraintParent, radius: 80, angle: 240),
    });
    _scene = MotionScene(
      states: {'横排': row, '竖排': column, '环形': orbit},
      duration: const Duration(milliseconds: 680),
      curve: Curves.easeInOut,
      transitions: [
        MotionTransition(
          start: row,
          end: column,
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOut,
          keyframes: const [
            MotionKeyframe(
              .5,
              targets: {
                'A': MotionKey(position: MotionPosition.pathRelative, percentY: -.4, rotation: -20),
                'B': MotionKey(scaleX: 1.25, scaleY: 1.25, opacity: .7),
                'C': MotionKey(position: MotionPosition.pathRelative, percentY: -.4, rotation: 20),
              },
            ),
          ],
        ),
      ],
    );
    // 预选横排到竖排的过渡，停在首帧，打开示例就能拖动进度条。
    _controller = MotionController.forScene(vsync: this, scene: _scene, initialState: '横排')
      ..transitionToState('竖排')
      ..progress = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _play() {
    if (_controller.progress == 1) _controller.progress = 0;
    _controller.forward();
  }

  void _reverse() {
    if (_controller.progress == 0) _controller.progress = 1;
    _controller.reverse();
  }

  Widget _stage() => SizedBox(
    height: 244,
    width: double.infinity,
    child: MotionLayout.controlled(
      controller: _controller,
      children: [
        for (final entry in _colors.entries)
          ConstraintChild(
            id: entry.key,
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: entry.value,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(entry.key, style: const TextStyle(color: Colors.white, fontSize: 22)),
            ),
          ),
      ],
    ),
  );

  Widget _controls() {
    final progress = _controller.progress;
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            for (final name in _scene.states.keys)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _controller.currentState == name
                      ? _blue
                      : const Color(0xffe7edff),
                  foregroundColor: _controller.currentState == name ? Colors.white : _ink,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onPressed: () => _controller.transitionToState(name),
                child: Text(name),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Text('进度  ${(progress * 100).round()}%', style: const TextStyle(color: _ink)),
              const Spacer(),
              // 只有横排和竖排之间定义了关键帧。环形走场景的默认过渡。
              for (final key in _controller.transition.keyframes)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: _blue),
                  onPressed: () => _controller.progress = key.progress,
                  child: Text('${(key.progress * 100).round()}% 关键帧'),
                ),
            ],
          ),
        ),
        Semantics(
          label: '动画进度',
          child: Slider(
            key: const Key('progress'),
            value: progress,
            activeColor: _blue,
            inactiveColor: const Color(0xffd7dff7),
            onChanged: (value) => _controller.progress = value,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final (label, icon, action) in [
              ('反放', Icons.fast_rewind_rounded, _reverse),
              ('暂停', Icons.pause_rounded, _controller.stop),
              ('播放', Icons.play_arrow_rounded, _play),
            ])
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: _blue,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: action,
                icon: Icon(icon),
                label: Text(label),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xfff6f8ff),
    child: Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text(
                'MotionLayout',
                style: TextStyle(fontSize: 24, color: _ink, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                '切换布局或拖动进度条，观察三个节点的变化',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xff526982)),
              ),
              _stage(),
              ListenableBuilder(listenable: _controller, builder: (_, _) => _controls()),
            ],
          ),
        ),
      ),
    ),
  );
}
