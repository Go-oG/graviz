R Function(T) constant<T, R>(R result) {
  return (T t) => result;
}

R Function(A, B) constant2<A, B, R>(R result) {
  return (a, b) => result;
}
