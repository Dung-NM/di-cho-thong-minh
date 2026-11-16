// Dữ liệu máy chủ trả về ở GET /me: tôi là ai, ở nhà nào, có lời mời nào.

typedef Json = Map<String, dynamic>;

List<T> _list<T>(Object? json, T Function(Json) read) => [for (final item in json! as List) read(item as Json)];

class Me {
  Me.fromJson(Json j) : id = j['id'] as int, name = j['name'] as String, email = j['email'] as String, isAdmin = j['isAdmin'] as bool;

  final int id;
  final String name;
  final String email;
  final bool isAdmin;
}

class Member {
  Member.fromJson(Json j) : id = j['id'] as int, name = j['name'] as String, email = j['email'] as String, isOwner = j['isOwner'] as bool;

  final int id;
  final String name;
  final String email;
  final bool isOwner;
}

/// Lời mời nhà mình đã gửi, đang chờ trả lời.
class PendingInvite {
  PendingInvite.fromJson(Json j) : id = j['id'] as int, email = j['email'] as String;

  final int id;
  final String email;
}

class Household {
  Household.fromJson(Json j)
    : id = j['id'] as int,
      name = j['name'] as String,
      isOwner = j['isOwner'] as bool,
      warnDays = j['warnDays'] as int,
      members = _list(j['members'], Member.fromJson),
      pending = _list(j['pending'], PendingInvite.fromJson);

  final int id;
  final String name;

  /// Người đang đăng nhập có phải chủ hộ không.
  final bool isOwner;
  final int warnDays;
  final List<Member> members;
  final List<PendingInvite> pending;
}

/// Lời mời gửi cho tôi.
class ReceivedInvite {
  ReceivedInvite.fromJson(Json j) : id = j['id'] as int, householdName = j['householdName'] as String, invitedBy = j['invitedBy'] as String;

  final int id;
  final String householdName;
  final String invitedBy;
}

class Snapshot {
  Snapshot.fromJson(Json j)
    : me = Me.fromJson(j['me'] as Json),
      household = j['household'] == null ? null : Household.fromJson(j['household'] as Json),
      invites = _list(j['invites'], ReceivedInvite.fromJson);

  final Me me;
  final Household? household;
  final List<ReceivedInvite> invites;
}
