import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'local_store.dart';
import 'models.dart';
import 'token_store.dart';

/// App đang ở đâu. Mỗi giá trị ứng với một màn gốc.
enum Stage { starting, offline, signedOut, noHousehold, ready }

/// Phiên đăng nhập và gia đình hiện tại. Màn hình chỉ đọc từ đây.
class Session extends ChangeNotifier {
  Session(this._api, this._store, this.local) {
    _api.onSignedOut = () => _close(notice: 'Phiên đăng nhập đã hết. Bạn đăng nhập lại nhé.');
  }

  final ApiClient _api;

  /// Cho các phần dữ liệu khác dùng chung phiên đăng nhập này.
  ApiClient get api => _api;
  final TokenStore _store;

  /// Dữ liệu giữ trên máy để dùng lúc mất mạng; đăng xuất thì xóa hết.
  final LocalStore local;

  Stage stage = Stage.starting;
  Snapshot? _snapshot;
  String offlineMessage = '';
  String? _notice;
  int _asked = 0, _applied = 0;

  Me get me => _snapshot!.me;
  Household get household => _snapshot!.household!;
  List<ReceivedInvite> get invites => _snapshot?.invites ?? const [];

  /// Lời báo cho màn gốc kế tiếp, mỗi lời chỉ hiện một lần.
  String? takeNotice() {
    final text = _notice;
    _notice = null;
    return text;
  }

  Future<void> start() async {
    _api.token = await _store.read();
    if (_api.token == null) return _go(Stage.signedOut);
    // Đã ở trong nhà từ lần trước thì vào thẳng bằng dữ liệu trên máy, không bắt đứng chờ mạng.
    _snapshot = await _readSaved();
    if (_snapshot == null) return retry();
    _go(Stage.ready);
    await refreshQuietly();
  }

  Future<Snapshot?> _readSaved() async {
    try {
      final text = await local.read(Saved.me);
      final saved = text == null ? null : Snapshot.fromJson(jsonDecode(text) as Json);
      return saved?.household == null ? null : saved;
    } on Object {
      return null; // không đọc được thì hỏi máy chủ như lần đầu
    }
  }

  /// Lấy lại dữ liệu; mất mạng thì chuyển sang màn báo lỗi nếu chưa có gì để hiện.
  Future<void> retry() async {
    if (_snapshot == null) _go(Stage.starting);
    try {
      await refresh();
    } on ApiException catch (e) {
      if (_snapshot != null || _api.token == null) return;
      offlineMessage = e.message;
      _go(Stage.offline);
    }
  }

  Future<void> refresh() => _load(() => _api.get('/me'));

  /// Làm mới ngầm khi quay lại app hoặc đổi tab: lỗi mạng thì giữ nguyên thứ đang hiện.
  Future<void> refreshQuietly() async {
    if (_snapshot == null) return;
    try {
      await refresh();
    } on ApiException {
      return;
    }
  }

  // ---------- Tài khoản ----------

  /// Trả về số giây phải chờ trước khi được gửi lại mã.
  Future<int> register({required String name, required String email, required String password}) async =>
      _resendIn(await _api.post('/auth/register', {'name': name, 'email': email, 'password': password}));

  Future<int> resendCode(String email, {required bool forReset}) async =>
      _resendIn(await _api.post('/auth/resend', {'email': email, 'purpose': forReset ? 'reset' : 'verify'}));

  static int _resendIn(Object? data) => (data! as Json)['resendIn'] as int;

  Future<void> verifyEmail({required String email, required String password, required String code}) async =>
      _open(await _api.post('/auth/verify', {'email': email, 'password': password, 'code': code}));

  Future<void> login(String email, String password) async => _open(await _api.post('/auth/login', {'email': email, 'password': password}));

  Future<void> resetPassword({required String email, required String code, required String password}) =>
      _api.post('/auth/reset', {'email': email, 'code': code, 'password': password});

  Future<void> _open(Object? data) async {
    final token = (data! as Json)['token'] as String;
    _api.token = token;
    await _store.write(token);
    await retry();
  }

  /// Thoát ngay trên máy; báo máy chủ hủy phiên được thì tốt, mất mạng cũng không giữ người dùng lại.
  Future<void> logout() async {
    unawaited(_api.post('/auth/logout').then<void>((_) {}, onError: (_) {}));
    await _close(forget: Saved.all);
  }

  /// Phiên hết hạn thì các món đã đánh dấu mà chưa gửi vẫn được giữ, người đó đăng nhập lại là gửi tiếp.
  Future<void> _close({String? notice, List<String> forget = const [Saved.me, Saved.home]}) async {
    _api.token = null;
    _snapshot = null;
    _applied = _asked; // câu trả lời còn đang về của phiên cũ bị bỏ qua
    _notice = notice;
    _go(Stage.signedOut);
    await _store.write(null);
    for (final name in forget) {
      await local.write(name, null);
    }
  }

  /// Mã để máy chủ đẩy thông báo tới điện thoại này.
  Future<void> registerDevice(String token) => _api.post('/me/device', {'token': token});

  // ---------- Gia đình ----------

  Future<void> createHousehold(String name) => _change(() => _api.post('/household', {'name': name}), entered: (h) => 'Đã tạo gia đình ${h.name}');
  Future<void> acceptInvite(ReceivedInvite i) => _change(() => _api.post('/invites/${i.id}/accept'), entered: (h) => 'Bạn đã vào gia đình ${h.name}');
  Future<void> declineInvite(ReceivedInvite i) => _change(() => _api.post('/invites/${i.id}/decline'));
  Future<void> invite(String email) => _change(() => _api.post('/household/invites', {'email': email}));
  Future<void> cancelInvite(PendingInvite p) => _change(() => _api.delete('/household/invites/${p.id}'));
  Future<void> setWarnDays(int days) => _change(() => _api.put('/household/warn-days', {'warnDays': days}));
  Future<void> removeMember(Member m) => _change(() => _api.delete('/household/members/${m.id}'));

  Future<void> _change(Future<Object?> Function() send, {String Function(Household)? entered}) async {
    try {
      await _load(send, entered: entered);
    } on ApiException catch (e) {
      // Bị từ chối thường vì người khác vừa đổi gì đó: lấy lại để màn hình đúng với hiện tại.
      if (!e.offline && e.field == null) unawaited(refreshQuietly());
      rethrow;
    }
  }

  Future<void> _load(Future<Object?> Function() send, {String Function(Household)? entered}) async {
    final turn = ++_asked;
    final data = await send();
    if (turn <= _applied) return; // có câu trả lời mới hơn đã về trước
    _applied = turn;
    local.write(Saved.me, jsonEncode(data)).ignore();
    final before = _snapshot?.household;
    final next = _snapshot = Snapshot.fromJson(data! as Json);
    final now = next.household;
    if (before != null && now == null) _notice = 'Bạn không còn trong gia đình ${before.name}';
    if (before == null && now != null) _notice = entered?.call(now);
    _go(now == null ? Stage.noHousehold : Stage.ready);
  }

  void _go(Stage next) {
    stage = next;
    notifyListeners();
  }
}
