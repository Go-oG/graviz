import 'dart:async';

abstract interface class DataTransform<D> {
  const DataTransform();

  FutureOr<List<D>> transform(List<D> input);
}

abstract class GeneralDataTransform implements DataTransform<Map<String, Object?>> {
  const GeneralDataTransform();
}

class CustomTransform<D> implements DataTransform<D> {
  final FutureOr<List<D>> Function(List<D> input) callFun;

  const CustomTransform(this.callFun);

  @override
  FutureOr<List<D>> transform(List<D> input) async {
    return await callFun(input);
  }
}
