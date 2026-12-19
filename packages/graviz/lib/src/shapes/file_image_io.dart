import 'dart:io' show File;

import 'package:flutter/painting.dart';

export 'dart:io' show File;

ImageProvider createFileImage(File file, double scale) => FileImage(file, scale: scale);
