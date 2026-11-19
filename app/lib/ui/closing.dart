import 'package:material_ui/material_ui.dart';

extension Closing<T extends StatefulWidget> on State<T> {
  /// Màn hoặc bảng này còn mở, chưa bắt đầu đóng.
  bool get isOpen => mounted && (ModalRoute.of(context)?.isActive ?? true);

  /// Đóng lại và trả về [result]. Người dùng đã tự đóng trong lúc chờ mạng thì thôi, kẻo đóng nhầm màn đứng sau.
  void close([Object? result]) {
    if (isOpen) Navigator.of(context).pop(result);
  }
}
