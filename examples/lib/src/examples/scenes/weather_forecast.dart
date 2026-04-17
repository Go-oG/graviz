import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../source_code.g.dart';
import 'scene_support.dart';

const _hours = 24;
const _frameCount = 96;
const _frameDuration = Duration(milliseconds: 100);
const _animationDuration = Duration(milliseconds: 80);
const _temperatureColor = Color(0xffff4d4f);
const _weatherStyles = {
  'sunny': (label: '晴天', color: Color(0xfffaad14)),
  'cloudy': (label: '多云', color: Color(0xffbfbfbf)),
  'rainy': (label: '降雨', color: Color(0xff1890ff)),
  'night': (label: '夜间', color: Color(0xff434343)),
};
// 小时轴使用 band 分类布局；分类值必须是字符串：
// 数值分类在值域收集阶段只保留最小/最大值，无法得到完整的 24 个 band。
const _hourScale = ScaleSpec(type: ScaleType.band, innerPadding: 0.3, outerPadding: 0.1);
const _temperatureScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [10, 32],
  start0: false,
  nice: false,
);
const _rainfallScale = ScaleSpec(type: ScaleType.linear, domains: [0, 80], nice: false);
const _weatherAnimation = AnimationSpec(
  enter: null,
  update: AnimData(animation: MorphAnimation(), duration: _animationDuration, threshold: -1),
  exit: null,
);

final _frames = _generateWeatherFrames();

final _legend = SceneLegend(
  items: [
    const SceneLegendItem(label: '温度', color: _temperatureColor, width: 18, height: 3),
    for (final weather in _weatherStyles.values)
      SceneLegendItem(label: weather.label, color: weather.color),
  ],
);

final weatherForecastExample = ExampleItem.of(
  '天气预报动画',
  'assets/previews/scenes/weather_forecast.gif',
  sourceCode: exampleSources['scenes/weather_forecast.dart']!,
  builder: (_) => const _WeatherForecastExample(),
);

class _WeatherForecastExample extends StatefulWidget {
  const _WeatherForecastExample();

  @override
  State<_WeatherForecastExample> createState() => _WeatherForecastExampleState();
}

class _WeatherForecastExampleState extends SceneExampleState<_WeatherForecastExample> {
  late final DataProvider<Map<String, Object?>> _provider;

  @override
  int get frameCount => _frameCount;

  @override
  Duration get frameDuration => _frameDuration;

  @override
  ChartOption createChartOption() {
    _provider = createProvider(_frames.first, idGetter: _forecastId);
    return _buildWeatherOption(_provider);
  }

  @override
  void updateFrame(int frame) {
    _provider.setData(_frames[frame]);
  }

  @override
  Widget build(BuildContext context) {
    return SceneLayout(
      chart: chart,
      legend: _legend,
      controls: buildControls(label: _formatHour(currentFrame * 0.25)),
    );
  }
}

ChartOption _buildWeatherOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    padding: const EdgeInsets.all(16),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            scaleId: 'hour',
            title: const AxisTitle('时间 (小时)', align: Align.center),
            label: AxisLabel(interval: 3, formatter: (value) => value is String ? value : ''),
          ),
          const AxisSpec.ofY(
            scaleId: 'temperature',
            align: Align.start,
            title: AxisTitle.ofY('温度 (°C)'),
            splitLine: SplitLine(),
          ),
          const AxisSpec.ofY(
            scaleId: 'rainfall',
            align: Align.end,
            title: AxisTitle.ofY('降雨量 (mm)'),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: provider,
        baseline: AreaBaseline.normalizedZero,
        animation: _weatherAnimation,
        encoders: [
          ..._temperatureEncoders(),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(
              fillGradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66ff4d4f), Color(0x0dfff1f0)],
              ),
            ),
          ),
        ],
      ),
      IntervalMark<Map<String, Object?>>(
        dataProvider: provider,
        animation: _weatherAnimation,
        corner: const Corner.only(topLeft: 2, topRight: 2),
        encoders: [
          ..._hourEncoders(),
          yField('rainfall', fieldName: '降雨量 (mm)', scaleId: 'rainfall', scale: _rainfallScale),
          Encoder.valueOf(dim: Dim.maxWidth, value: 15),
          styleField(
            'weather',
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: _weatherStyles.keys.toList(),
              ranges: [
                for (final weather in _weatherStyles.values)
                  PaintStyle.fill(fillColor: weather.color.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ],
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: provider,
        animation: _weatherAnimation,
        encoders: [
          ..._temperatureEncoders(),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: _temperatureColor,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
            ),
          ),
        ],
      ),
    ],
    toolTip: sceneTooltip(
      title: '模拟天气预报',
      describe: (row) {
        final hour = (row['hour'] as num).toDouble();
        return (
          title: '${_formatHour(hour)} · ${_weatherStyles[row['weather']]?.label}',
          desc: [
            '温度：${(row['temperature'] as num).toStringAsFixed(1)}°C',
            '降雨量：${row['rainfall']} mm',
            '风速：${(row['windSpeed'] as num).toStringAsFixed(1)} m/s',
          ].join('\n'),
          value: row['temperature'],
        );
      },
    ),
    interactions: [_WeatherTooltipInteraction()],
  );
}

class _WeatherTooltipInteraction extends TooltipInteraction {
  _WeatherTooltipInteraction() : super(shared: true, crosshairsX: true);

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) {
    // 由每小时的柱形提供完整气象提示，避免温度线和区域产生重复条目
    return super.markViewsOfCoord(coord).where((view) => view.mark is IntervalMark);
  }
}

List<Encoder<Map<String, Object?>>> _hourEncoders() => [
  Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['key']),
  xField('hourKey', fieldName: '时间', scaleId: 'hour', scale: _hourScale),
];

List<Encoder<Map<String, Object?>>> _temperatureEncoders() => [
  ..._hourEncoders(),
  yField('temperature', fieldName: '温度 (°C)', scaleId: 'temperature', scale: _temperatureScale),
  Encoder.valueOf(dim: Dim.series, value: 'temperature'),
];

List<List<Map<String, Object?>>> _generateWeatherFrames() {
  final random = math.Random(42);
  final hourly = List.generate(_hours, (hour) {
    // 温度夜间较低、午后较高，降雨主要出现在凌晨和午后
    final temperature =
        20 + 8 * math.sin((hour - 6) * math.pi / 12) + (random.nextDouble() - 0.5) * 2;
    final double rainfall;
    if (hour >= 14 && hour <= 18) {
      rainfall = math.max(0, 30 + (random.nextDouble() - 0.3) * 40);
    } else if (hour >= 2 && hour <= 5) {
      rainfall = math.max(0, 10 + (random.nextDouble() - 0.5) * 20);
    } else {
      rainfall = random.nextDouble() * 5;
    }
    final windSpeed = hour >= 6 && hour <= 18
        ? 3 + random.nextDouble() * 4
        : 1 + random.nextDouble() * 2;
    return (temperature: temperature, rainfall: rainfall, windSpeed: windSpeed);
  });

  return List.generate(_frameCount, (frame) {
    final offset = frame * 0.25;
    return List.generate(_hours, (slot) {
      // 每个槽位展示当前窗口内对应的时钟小时，窗口随时间向前滑动
      final clockHour = (slot + offset) % _hours;
      final index = clockHour.floor();
      final nextIndex = (index + 1) % _hours;
      final fraction = clockHour - index;
      final current = hourly[index];
      final following = hourly[nextIndex];
      final temperature = _interpolate(current.temperature, following.temperature, fraction);
      final rainfall = _interpolate(current.rainfall, following.rainfall, fraction);
      final windSpeed = _interpolate(current.windSpeed, following.windSpeed, fraction);
      final weather = rainfall > 20
          ? 'rainy'
          : rainfall > 5
          ? 'cloudy'
          : clockHour < 6 || clockHour > 20
          ? 'night'
          : 'sunny';
      return <String, Object?>{
        'key': slot,
        'hourKey': _formatHour(clockHour),
        'hour': clockHour,
        'temperature': (temperature * 10).round() / 10,
        'rainfall': rainfall.round(),
        'windSpeed': (windSpeed * 10).round() / 10,
        'weather': weather,
      };
    });
  });
}

double _interpolate(double a, double b, double fraction) => a + (b - a) * fraction;

String _formatHour(num hour) {
  final minutes = (hour * 60).round() % (24 * 60);
  return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}

String _forecastId(Map<String, Object?> row) => '${row['key']}';
