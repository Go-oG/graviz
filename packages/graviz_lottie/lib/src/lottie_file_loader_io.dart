import 'dart:io' show File;

import 'package:lottie/lottie.dart';

export 'dart:io' show File;

Future<LottieComposition> loadLottieFile(Object file) =>
    FileLottie(file as File).load();
