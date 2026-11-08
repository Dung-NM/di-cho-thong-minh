/// Các nấc của nút cộng trừ: số nhỏ nhích từng chút, số lớn nhảy xa hơn để không phải bấm hàng chục lần.
class Ladder {
  const Ladder(this.steps, this.max);

  /// (đến số này, mỗi lần nhích từng này)
  final List<(int, int)> steps;
  final int max;

  static const days = Ladder([(14, 1), (30, 2), (90, 10), (360, 30)], 3650);
  static const amount = Ladder([(200, 10), (1000, 50), (5000, 100)], 100000);

  Iterable<int> get _rungs sync* {
    var n = 0;
    for (final (to, by) in [...steps, (max, steps.last.$2)]) {
      while (n + by <= to) {
        yield n += by;
      }
    }
  }

  int up(num value) => _rungs.firstWhere((r) => r > value, orElse: () => max);

  /// Null khi đã ở nấc thấp nhất.
  int? down(num value) => _rungs.takeWhile((r) => r < value).lastOrNull;
}
