import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../ui/buttons.dart';
import '../../ui/overlays.dart';
import '../../ui/states.dart';
import '../../ui/tokens.dart';

/// Tải dữ liệu cho một màn quản trị: chờ, báo lỗi, thử lại, kéo để làm mới.
mixin AdminLoad<D, W extends StatefulWidget> on State<W> {
  final messenger = GlobalKey<ScaffoldMessengerState>();
  D? data;
  String? _error;
  int _asked = 0;

  Future<D> fetch();

  /// Chỉ nhận câu trả lời của lần hỏi cuối, kẻo gõ nhanh thì kết quả cũ đè lên kết quả mới.
  Future<void> load() async {
    final turn = ++_asked;
    if (_error != null) setState(() => _error = null);
    try {
      final next = await fetch();
      if (mounted && turn == _asked) setState(() => data = next);
    } on ApiException catch (e) {
      if (!mounted || turn != _asked) return;
      data == null ? setState(() => _error = e.message) : toast(e.message);
    }
  }

  void toast(String message) => showToastOn(messenger.currentState!, message);

  @override
  void initState() {
    super.initState();
    load();
  }

  Widget? get retryButton => data == null && _error != null ? PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: load) : null;

  Widget loaded(List<Widget> Function(D data) children) {
    final d = data;
    if (d == null) {
      return _error != null
          ? EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được', message: _error!)
          : Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green)));
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: children(d),
      ),
    );
  }
}

/// Câu nói rõ vì sao danh sách trống.
class NothingHere extends StatelessWidget {
  const NothingHere(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
    child: Text(text, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.muted)),
  );
}
