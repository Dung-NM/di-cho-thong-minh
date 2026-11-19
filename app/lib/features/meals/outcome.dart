/// Kết quả của một việc trong phần bữa ăn, để màn đứng sau báo lại sau khi màn này đóng.
class Outcome {
  const Outcome(this.message, {this.undo, this.undone, this.showDay});

  final String message;

  /// Có thì kèm nút Hoàn tác.
  final Future<void> Function()? undo;

  /// Câu báo khi hoàn tác xong.
  final String? undone;

  /// Mở kế hoạch ở tuần có ngày này.
  final DateTime? showDay;
}
