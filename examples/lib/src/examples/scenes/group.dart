import '../../model/base.dart';
import 'funnel_conversion.dart' as e5;
import 'heartbeat_monitor.dart' as e2;
import 'horizon_chart.dart' as e10;
import 'network_pulse.dart' as e9;
import 'player.dart' as e0;
import 'radar_scan.dart' as e7;
import 'realtime_horizon_chart.dart' as e11;
import 'ripple_effect.dart' as e3;
import 'starry_sky.dart' as e6;
import 'stock_realtime.dart' as e1;
import 'wave_energy.dart' as e8;
import 'weather_forecast.dart' as e4;

final sceneGroup = ExampleGroup("场景可视化", [
  e10.horizonChartExample,
  e11.realtimeHorizonChartExample,
  e0.playerExample,
  e1.stockRealtimeExample,
  e2.heartbeatMonitorExample,
  e3.rippleEffectExample,
  e4.weatherForecastExample,
  e5.funnelConversionExample,
  e6.starrySkyExample,
  e7.radarScanExample,
  e8.waveEnergyExample,
  e9.networkPulseExample,
]);
