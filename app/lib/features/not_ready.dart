import 'package:flutter/widgets.dart';

import '../ui/overlays.dart';

/// Tạm dùng cho các nút mà chức năng thuộc đợt sau. Xóa tệp này khi nút cuối cùng có chức năng.
VoidCallback notReady(BuildContext context, String feature) => () => showToast(context, '$feature: đang được làm, chưa dùng được.');
