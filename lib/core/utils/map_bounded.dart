Future<List<R>> mapBounded<T, R>(
  Iterable<T> values,
  int concurrency,
  Future<R> Function(T value) convert,
) async {
  if (concurrency <= 0) {
    throw ArgumentError.value(concurrency, 'concurrency', '양수여야 합니다.');
  }
  final input = values.toList(growable: false);
  if (input.isEmpty) return <R>[];
  final output = List<R?>.filled(input.length, null);
  var next = 0;

  Future<void> worker() async {
    while (next < input.length) {
      final index = next++;
      output[index] = await convert(input[index]);
    }
  }

  await Future.wait(
    List.generate(concurrency.clamp(1, input.length), (_) => worker()),
  );
  return output.cast<R>();
}
