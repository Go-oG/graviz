import 'package:lottie/lottie.dart';

typedef File = Object;

Future<LottieComposition> loadLottieFile(Object file) {
  throw UnsupportedError(
    '当前平台不支持本地动画文件，请使用 LottieShapeSpec.memory、LottieShapeSpec.assets 或 LottieShapeSpec.network',
  );
}
