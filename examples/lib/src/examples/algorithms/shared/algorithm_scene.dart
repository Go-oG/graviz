import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// 算法可视化示例共享的配色，保持各组示例视觉一致
abstract final class AlgoColors {
  static const ink = Color(0xff111827);
  static const muted = Color(0xff667085);
  static const faint = Color(0xff94a3b8);
  static const line = Color(0xffe5e8ef);
  static const surface = Color(0xfff8fafc);
  static const blue = Color(0xff2f80ed);
  static const blueSoft = Color(0xffeff6ff);
  static const red = Color(0xffeb5757);
  static const redSoft = Color(0xfffef2f2);
  static const amber = Color(0xfff2994a);
  static const amberSoft = Color(0xfffffbeb);
  static const green = Color(0xff27ae60);
  static const greenSoft = Color(0xffecfdf5);
  static const teal = Color(0xff14b8a6);
  static const purple = Color(0xff9b51e0);
  static const purpleSoft = Color(0xfff5f3ff);
}

/// 步骤驱动的算法可视化舞台：自动播放 [stepBuilder] 生成的每一步，并提供统一的控制条
class AlgorithmScene extends StatefulWidget {
  final int stepCount;
  final Widget Function(BuildContext context, int step) stepBuilder;
  final Duration stepDuration;
  final Color accentColor;
  final double initialSpeed;

  const AlgorithmScene({
    super.key,
    required this.stepCount,
    required this.stepBuilder,
    this.stepDuration = const Duration(milliseconds: 1000),
    this.accentColor = AlgoColors.blue,
    this.initialSpeed = 1,
  });

  @override
  State<AlgorithmScene> createState() => _AlgorithmSceneState();
}

class _AlgorithmSceneState extends State<AlgorithmScene> {
  static const _speeds = [1.0, 2.0, 4.0];

  Timer? _timer;
  int _step = 0;
  bool _playing = true;
  late double _speed = widget.initialSpeed;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration get _tick {
    final micros = (widget.stepDuration.inMicroseconds / _speed).round();
    return Duration(microseconds: micros.clamp(1, 1 << 31));
  }

  void _startTimer() {
    _timer?.cancel();
    if (!_playing) {
      return;
    }
    _timer = Timer.periodic(_tick, (_) => _jumpTo(_step + 1));
  }

  void _jumpTo(int step) {
    final next = step >= widget.stepCount
        ? 0
        : (step < 0 ? widget.stepCount - 1 : step);
    if (mounted) {
      setState(() => _step = next);
    }
  }

  void _togglePlaying() {
    setState(() => _playing = !_playing);
    _startTimer();
  }

  void _changeSpeed(double speed) {
    setState(() => _speed = speed);
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Expanded(child: widget.stepBuilder(context, _step)),
          _AlgorithmControls(
            step: _step,
            total: widget.stepCount,
            playing: _playing,
            speed: _speed,
            speeds: _speeds,
            accentColor: widget.accentColor,
            onPrevious: () => _jumpTo(_step - 1),
            onNext: () => _jumpTo(_step + 1),
            onToggle: _togglePlaying,
            onSpeedChanged: _changeSpeed,
            onStepChanged: _jumpTo,
          ),
        ],
      ),
    );
  }
}

class _AlgorithmControls extends StatelessWidget {
  final int step;
  final int total;
  final bool playing;
  final double speed;
  final List<double> speeds;
  final Color accentColor;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToggle;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<int> onStepChanged;

  const _AlgorithmControls({
    required this.step,
    required this.total,
    required this.playing,
    required this.speed,
    required this.speeds,
    required this.accentColor,
    required this.onPrevious,
    required this.onNext,
    required this.onToggle,
    required this.onSpeedChanged,
    required this.onStepChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: AlgoColors.surface,
        border: Border(top: BorderSide(color: AlgoColors.line)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '上一步',
            visualDensity: VisualDensity.compact,
            onPressed: onPrevious,
            icon: const Icon(Icons.skip_previous),
          ),
          IconButton(
            tooltip: playing ? '暂停' : '播放',
            visualDensity: VisualDensity.compact,
            color: accentColor,
            onPressed: onToggle,
            icon: Icon(
              playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
              size: 30,
            ),
          ),
          IconButton(
            tooltip: '下一步',
            visualDensity: VisualDensity.compact,
            onPressed: onNext,
            icon: const Icon(Icons.skip_next),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                activeTrackColor: accentColor,
                thumbColor: accentColor,
              ),
              child: Slider(
                value: step.toDouble(),
                min: 0,
                max: (total - 1).toDouble(),
                divisions: total > 1 ? total - 1 : null,
                label: '${step + 1}',
                onChanged: (value) => onStepChanged(value.round()),
              ),
            ),
          ),
          PopupMenuButton<double>(
            tooltip: '播放速度',
            initialValue: speed,
            onSelected: onSpeedChanged,
            itemBuilder: (context) => [
              for (final option in speeds)
                PopupMenuItem(
                  value: option,
                  child: Text('${option.toStringAsFixed(0)}×'),
                ),
            ],
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AlgoColors.line),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${speed.toStringAsFixed(0)}×',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AlgoColors.muted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 58,
            child: Text(
              '${step + 1} / $total',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AlgoColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 示例顶部的状态说明 + 图例，窄屏时图例换行显示在说明下方
class AlgoHeader extends StatelessWidget {
  final String note;
  final String? detail;
  final List<Widget> legend;

  const AlgoHeader({
    super.key,
    required this.note,
    this.detail,
    this.legend = const [],
  });

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AlgoColors.ink,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 2),
          Text(
            detail!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AlgoColors.muted),
          ),
        ],
      ],
    );
    if (legend.isEmpty) {
      return title;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              title,
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: legend),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: title),
            const SizedBox(width: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: legend,
            ),
          ],
        );
      },
    );
  }
}

/// 小图例胶囊：圆点 + 文案
class AlgoLegendChip extends StatelessWidget {
  final Color color;
  final String label;

  const AlgoLegendChip(this.color, this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AlgoColors.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AlgoColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// 示例内容的统一留白与纵向布局
class AlgoStage extends StatelessWidget {
  final Widget header;
  final Widget child;

  const AlgoStage({super.key, required this.header, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 可视化画布的统一底板：浅色背景 + 细边框 + 圆角裁剪
class AlgoCanvasFrame extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AlgoCanvasFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xfffbfdff),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AlgoColors.line),
      ),
      child: child,
    );
  }
}
