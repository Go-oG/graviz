num toNum(Object? value) {
  if (value is num) {
    return value;
  }
  return num.tryParse('$value') ?? 0;
}
