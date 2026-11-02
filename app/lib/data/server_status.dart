import 'package:flutter/foundation.dart';

import 'api_client.dart';

enum ServerState { checking, ready, unreachable }

/// Theo dõi app có nói chuyện được với máy chủ không.
class ServerStatus extends ChangeNotifier {
  ServerStatus(this._api);

  final ApiClient _api;
  Future<void>? _running;
  bool _disposed = false;

  ServerState state = ServerState.checking;
  String message = '';

  /// Bấm thử lại nhiều lần liền nhau cũng chỉ gọi một lần.
  Future<void> check() => _running ??= _check().whenComplete(() => _running = null);

  Future<void> _check() async {
    _set(ServerState.checking);
    try {
      await _api.get('/health');
      _set(ServerState.ready);
    } on ApiException catch (e) {
      _set(ServerState.unreachable, e.message);
    }
  }

  void _set(ServerState next, [String text = '']) {
    if (_disposed) return;
    state = next;
    message = text;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
