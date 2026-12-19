import '../../../model/base.dart';
import 'paragraph.dart' as e0;
import 'poetry.dart' as e1;
import 'shape_wordle.dart';
import 'stem_leaf.dart' as e6;
import 'train.dart' as e2;
import 'word_cloud.dart' as e3;
import 'word_cloud_canvas.dart';
import 'word_cloud_english.dart' as e4;
import 'word_cloud_mask.dart' as e5;

final textGroup = ExampleGroup("文本", [
  e0.paragraphExample,
  e1.poetryExample,
  e2.trainExample,
  e3.wordCloudExample,
  e4.wordCloudEnglishExample,
  e5.wordCloudMaskExample,
  shapeWordleExample,
  e6.stemLeafExample,
  wordCloudCanvasExample,
]);
