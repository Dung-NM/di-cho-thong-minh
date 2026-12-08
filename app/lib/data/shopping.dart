import 'package:flutter/foundation.dart';

import 'catalog.dart';
import 'dates.dart';
import 'models.dart';

/// BR-07. [name] là giá trị máy chủ dùng.
enum ListStatus {
  draft('Nháp'),
  shopping('Đang mua'),
  done('Hoàn thành'),
  cancelled('Đã hủy');

  const ListStatus(this.label);

  final String label;

  bool get isOpen => this == draft || this == shopping;
}

/// Một lần mua: thực mua bao nhiêu, cất đâu, hạn nào, giá bao nhiêu (FR-05).
@immutable
class Purchase {
  const Purchase({required this.quantity, required this.place, this.expiresOn, this.estimated = false, this.price}) : by = null;

  Purchase.fromJson(Json j)
    : quantity = (j['quantity'] as num).toDouble(),
      place = j['location'] == null ? null : Place.values.byName(j['location'] as String),
      expiresOn = j['expiresOn'] == null ? null : parseDay(j['expiresOn'] as String),
      estimated = j['estimated'] as bool,
      price = (j['price'] as num?)?.toInt(),
      by = j['by'] as int?;

  /// Theo đơn vị của dòng trong danh sách.
  final double quantity;

  /// Null là món đã được lấy hết khỏi tủ.
  final Place? place;
  final DateTime? expiresOn;
  final bool estimated;

  /// Đồng, cho cả dòng.
  final int? price;

  /// Mã người mua. Null khi vừa đánh dấu trên máy này mà chưa gửi, hoặc người đó đã xóa tài khoản.
  final int? by;

  Json toJson() => {
    'quantity': quantity,
    'location': place?.name,
    'expiresOn': expiresOn == null ? null : formatDay(expiresOn!),
    'estimated': estimated,
    'price': price,
  };
}

class ShoppingItem {
  ShoppingItem.fromJson(Json j)
    : id = j['id'] as int,
      foodId = j['foodId'] as int,
      quantity = (j['quantity'] as num).toDouble(),
      unitId = j['unitId'] as int,
      version = j['version'] as int,
      assignedTo = j['assignedTo'] as int?,
      bought = j['bought'] == null ? null : Purchase.fromJson(j['bought'] as Json),
      markKey = (j['bought'] as Json?)?['key'] as String?;

  ShoppingItem._(ShoppingItem i, this.bought, this.markKey) : id = i.id, foodId = i.foodId, quantity = i.quantity, unitId = i.unitId, version = i.version, assignedTo = i.assignedTo;

  final int id;
  final int foodId;
  final double quantity;
  final int unitId;
  final int version;

  /// Mã người được giao mua, null là chưa giao.
  final int? assignedTo;

  /// Null là chưa mua.
  final Purchase? bought;

  /// Mã của lần đánh dấu đang có. Sửa hay bỏ đánh dấu phải nêu đúng mã này.
  final String? markKey;

  ShoppingItem after(Mark mark) => mark.purchase == null ? ShoppingItem._(this, null, null) : ShoppingItem._(this, mark.purchase, mark.key);
}

class ShoppingList {
  ShoppingList.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      startsOn = parseDay(j['startsOn'] as String),
      endsOn = parseDay(j['endsOn'] as String),
      status = ListStatus.values.byName(j['status'] as String),
      fromPlan = j['fromPlan'] as bool? ?? false, // dữ liệu bản cũ lưu trên máy chưa có
      items = [for (final x in (j['items'] as List).cast<Json>()) ShoppingItem.fromJson(x)];

  ShoppingList._(ShoppingList l, this.items) : id = l.id, name = l.name, startsOn = l.startsOn, endsOn = l.endsOn, status = l.status, fromPlan = l.fromPlan;

  final int id;
  final String name;
  final DateTime startsOn;
  final DateTime endsOn;
  final ListStatus status;

  /// Tạo từ kế hoạch bữa ăn (FR-12).
  final bool fromPlan;
  final List<ShoppingItem> items;

  int get boughtCount => items.where((i) => i.bought != null).length;
  bool hasWaiting(int foodId) => items.any((i) => i.foodId == foodId && i.bought == null);

  /// "CN 27/12" hoặc "27/12 đến 2/1".
  String span(DateTime today) => startsOn == endsOn ? '${weekdayShort(startsOn)} ${dateNear(startsOn, today)}' : '${dateNear(startsOn, today)} đến ${dateNear(endsOn, today)}';

  /// Danh sách sau khi áp các việc còn chờ gửi; [last] là việc cuối cùng của từng dòng.
  ShoppingList after(Map<int, Mark> last) =>
      status == ListStatus.shopping && items.any((i) => last.containsKey(i.id)) ? ShoppingList._(this, [for (final i in items) last[i.id] == null ? i : i.after(last[i.id]!)]) : this;
}

enum MarkAction { buy, edit, unbuy }

/// Một lần đánh dấu, sửa hoặc bỏ đánh dấu, chờ gửi lên máy chủ.
@immutable
class Mark {
  const Mark({required this.action, required this.requestId, required this.key, required this.itemId, required this.name, required this.day, this.purchase});

  Mark.fromJson(Json j)
    : action = MarkAction.values.byName(j['action'] as String),
      requestId = j['requestId'] as String,
      key = j['key'] as String,
      itemId = j['itemId'] as int,
      name = j['name'] as String,
      day = parseDay(j['day'] as String),
      purchase = j['quantity'] == null ? null : Purchase.fromJson(j);

  final MarkAction action;

  /// Mỗi việc một mã, gửi lại bao nhiêu lần máy chủ cũng chỉ làm một lần (NFR-05).
  final String requestId;

  /// Mã của lần đánh dấu mà việc này nói tới.
  final String key;
  final int itemId;

  /// Tên món, để báo cho đúng khi không ghi được.
  final String name;

  /// Ngày bấm, có thể trước ngày gửi được.
  final DateTime day;

  /// Null khi bỏ đánh dấu.
  final Purchase? purchase;

  Json toJson() => {'action': action.name, 'requestId': requestId, 'key': key, 'itemId': itemId, 'name': name, 'day': formatDay(day), ...?purchase?.toJson()};
}
