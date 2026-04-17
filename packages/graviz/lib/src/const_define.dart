import 'dart:io';
import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart' hide Curve;

const kHalfPi = pi / 2;
const kTwoPi = 2 * pi;
const kPowPi = pi * pi;
const kAccuracy = 1e-9;

bool isWeb = kIsWeb;

bool isPhone = !kIsWeb && (Platform.isIOS || Platform.isAndroid);

bool isDesktop = kIsWeb || Platform.isMacOS || Platform.isWindows || Platform.isFuchsia || Platform.isLinux;

void kNoActionFun() {}

const Map<String, Curve> curveAliasMap = {
  "linear": Curves.linear,
  "decelerate": Curves.decelerate,
  "fastLinearToSlowEaseIn": Curves.fastLinearToSlowEaseIn,
  "fastEaseInToSlowEaseOut": Curves.fastEaseInToSlowEaseOut,
  "ease": Curves.ease,
  "easeIn": Curves.easeIn,
  "easeInToLinear": Curves.easeInToLinear,
  "easeInSine": Curves.easeInSine,
  "easeInQuad": Curves.easeInQuad,
  "easeInCubic": Curves.easeInCubic,
  "easeInQuart": Curves.easeInQuart,
  "easeInQuint": Curves.easeInQuint,
  "easeInExpo": Curves.easeInExpo,
  "easeInCirc": Curves.easeInCirc,
  "easeInBack": Curves.easeInBack,
  "easeOut": Curves.easeOut,
  "linearToEaseOut": Curves.linearToEaseOut,
  "easeOutSine": Curves.easeOutSine,
  "easeOutQuad": Curves.easeOutQuad,
  "easeOutCubic": Curves.easeOutCubic,
  "easeOutQuart": Curves.easeOutQuart,
  "easeOutQuint": Curves.easeOutQuint,
  "easeOutExpo": Curves.easeOutExpo,
  "easeOutCirc": Curves.easeOutCirc,
  "easeOutBack": Curves.easeOutBack,
  "easeInOut": Curves.easeInOut,
  "easeInOutSine": Curves.easeInOutSine,
  "easeInOutQuad": Curves.easeInOutQuad,
  "easeInOutCubic": Curves.easeInOutCubic,
  "easeInOutCubicEmphasized": Curves.easeInOutCubicEmphasized,
  "easeInOutQuart": Curves.easeInOutQuart,
  "easeInOutQuint": Curves.easeInOutQuint,
  "easeInOutExpo": Curves.easeInOutExpo,
  "easeInOutCirc": Curves.easeInOutCirc,
  "easeInOutBack": Curves.easeInOutBack,
  "fastOutSlowIn": Curves.fastOutSlowIn,
  "slowMiddle": Curves.slowMiddle,
  "bounceIn": Curves.bounceIn,
  "bounceOut": Curves.bounceOut,
  "bounceInOut": Curves.bounceInOut,
  "elasticIn": Curves.elasticIn,
  "elasticOut": Curves.elasticOut,
  "elasticInOut": Curves.elasticInOut,
};

const Map<String, AnimationTransform> animationAliasMap = {
  "growInX": GrowInXAnimation(),
  "growInY": GrowInYAnimation(),
  "scaleInX": ScaleInXAnimation(),
  "scaleOutX": ScaleOutXAnimation(),
  "scaleInY": ScaleInYAnimation(),
  "scaleOutY": ScaleOutYAnimation(),
  "waveIn": WaveInAnimation(),
  "zoomIn": ZoomInAnimation(),
  "zoomOut": ZoomOutAnimation(),
  "fadeIn": FadeInAnimation(),
  "fadeOut": FadeOutAnimation(),
  "lineWidthIn": LineWidthAnimation(0, 1.5),
  "lineWidthOut": LineWidthAnimation(1.5, 0),
};


