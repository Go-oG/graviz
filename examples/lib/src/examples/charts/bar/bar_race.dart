import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _startYear = 2010;
const _endYear = 2024;
const _topCount = 10;

final class _CountryGdp {
  final String country;
  final Color color;
  double value;

  _CountryGdp(this.country, this.value, this.color);
}

final _countries = [
  _CountryGdp('美国', 10.0, Color(0xff2f80ed)),
  _CountryGdp('中国', 10, Color(0xff27ae60)),
  _CountryGdp('日本', 10, Color(0xfff2994a)),
  _CountryGdp('德国', 10, Color(0xff9b51e0)),
  _CountryGdp('印度', 10, Color(0xffeb5757)),
  _CountryGdp('英国', 10, Color(0xff00a0a8)),
  _CountryGdp('法国', 10, Color(0xfff2c94c)),
  _CountryGdp('意大利', 10, Color(0xff6fcf97)),
  _CountryGdp('加拿大', 10, Color(0xff56ccf2)),
  _CountryGdp('巴西', 10, Color(0xffbb6bd9)),
  _CountryGdp('俄罗斯', 10, Color(0xfff2994a)),
  _CountryGdp('韩国', 10, Color(0xff2d9cdb)),
  _CountryGdp('澳大利亚', 10, Color(0xff219653)),
  _CountryGdp('西班牙', 10, Color(0xfff2994a)),
];

ChartOption buildGdpBarRacePreview() {
  return _buildRaceOption(
    DataProvider.of<Map<String, Object?>>(_rowsForYear(_endYear), idGetter: _idOf),
  );
}

class GdpBarRaceExample extends StatefulWidget {
  const GdpBarRaceExample({super.key});

  @override
  State<GdpBarRaceExample> createState() => _GdpBarRaceExampleState();
}

class _GdpBarRaceExampleState extends State<GdpBarRaceExample> {
  late final DataProvider<Map<String, Object?>> _provider;
  late final ChartOption _option;
  Timer? _timer;
  int _year = _startYear;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    _provider = DataProvider.of<Map<String, Object?>>(_rowsForYear(_year), idGetter: _idOf);
    _option = _buildRaceOption(_provider);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: Chart(_option)),
              Positioned(
                right: 28,
                bottom: 18,
                child: IgnorePointer(
                  child: Text(
                    '$_year',
                    style: TextStyle(
                      fontSize: _yearFontSize(context),
                      fontWeight: FontWeight.w900,
                      color: const Color(0xff111827).withAlpha(38),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _RaceControls(
          year: _year,
          playing: _playing,
          onPrevious: () => _jumpTo(_year - 1),
          onNext: () => _jumpTo(_year + 1),
          onToggle: _togglePlaying,
          onYearChanged: _jumpTo,
        ),
      ],
    );
  }

  void _startTimer() {
    _timer?.cancel();
    if (!_playing) {
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      _jumpTo(_year + 1);
    });
  }

  void _togglePlaying() {
    setState(() {
      _playing = !_playing;
    });
    _startTimer();
  }

  void _jumpTo(int year) {
    final next = year > _endYear ? _startYear : (year < _startYear ? _endYear : year);
    _provider.setData(_rowsForYear(next), label: '$next');
    if (mounted) {
      setState(() {
        _year = next;
      });
    }
  }

  double _yearFontSize(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 520) {
      return 48;
    }
    if (width < 900) {
      return 72;
    }
    return 96;
  }
}

class _RaceControls extends StatelessWidget {
  final int year;
  final bool playing;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToggle;
  final ValueChanged<int> onYearChanged;

  const _RaceControls({
    required this.year,
    required this.playing,
    required this.onPrevious,
    required this.onNext,
    required this.onToggle,
    required this.onYearChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: Color(0xfff8fafc),
        border: Border(top: BorderSide(color: Color(0xffe5e8ef))),
      ),
      child: Row(
        children: [
          IconButton(tooltip: '上一年', onPressed: onPrevious, icon: const Icon(Icons.skip_previous)),
          IconButton(
            tooltip: playing ? '暂停' : '播放',
            onPressed: onToggle,
            icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
          ),
          IconButton(tooltip: '下一年', onPressed: onNext, icon: const Icon(Icons.skip_next)),
          const SizedBox(width: 12),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 3),
              child: Slider(
                value: year.toDouble(),
                min: _startYear.toDouble(),
                max: _endYear.toDouble(),
                divisions: _endYear - _startYear,
                label: '$year',
                onChanged: (value) => onYearChanged(value.round()),
              ),
            ),
          ),
          SizedBox(
            width: 54,
            child: Text(
              '$year',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xff111827),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

ChartOption _buildRaceOption(DataProvider<Map<String, Object?>> provider) {
  return ChartOption(
    animation: null,
    padding: const EdgeInsets.fromLTRB(32, 26, 72, 34),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            line: null,
            label: AxisLabel(style: LabelStyle(textStyle: TextStyle(fontSize: 11))),
          ),
          AxisSpec.ofY(
            tick: AxisTick(inside: false),
            animation: AnimationSpec(),
            label: AxisLabel(
              style: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Colors.black)),
            ),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: provider,
        corner: const Corner.all(4),
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['country']),
          xField<Map<String, Object?>>('gdp', fieldName: 'GDP'),
          yField<Map<String, Object?>>(
            'country',
            fieldName: '国家',
            scale: const ScaleSpec(innerPadding: 0.24),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => PaintStyle.fill(fillColor: row['color'] as Color),
          ),
        ],
        transforms: const [
          SortYMarkTransform(by: Dim.x, reverse: true, ordinal: true, slice: _topCount),
        ],
        animation: const AnimationSpec(
          enter: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 900)),
          exit: null,
        ),
      ),
    ],
  );
}

List<Map<String, Object?>> _rowsForYear(int year) {
  final random = math.Random();
  List<Map<String, Object>> mapList = _countries.map((country) {
    var v = country.value;
    v += random.nextDouble() * 3;
    country.value = v;
    return {'country': country.country, 'year': year, 'gdp': v, 'color': country.color};
  }).toList();

  return mapList;
}

String _idOf(Map<String, Object?> row) => row['country'] as String;

final barRaceExample = ExampleItem(
  '动态排序水平条形图',
  'assets/previews/charts/bar/bar_race.png',
  sourceCode: exampleSources['charts/bar/bar_race.dart']!,
  option: buildGdpBarRacePreview(),
  builder: (_) => const GdpBarRaceExample(),
);
