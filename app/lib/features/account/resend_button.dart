import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../ui/buttons.dart';
import '../../ui/tokens.dart';

/// Nút "Gửi lại mã", khóa và đếm ngược trong lúc máy chủ chưa cho gửi tiếp.
class ResendButton extends StatefulWidget {
  const ResendButton({super.key, required this.resendIn, required this.onResend});

  final int resendIn;

  /// Trả về số giây phải chờ cho lần sau.
  final Future<int> Function() onResend;

  @override
  State<ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<ResendButton> {
  Timer? _timer;
  int _left = 0;
  bool _sending = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _countFrom(widget.resendIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _countFrom(int seconds) {
    _timer?.cancel();
    _left = seconds;
    if (seconds <= 0) return;
    // Tính theo giờ thật nên app nằm nền một lúc quay lại vẫn đúng.
    final end = DateTime.now().add(Duration(seconds: seconds));
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = (end.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      setState(() => _left = left < 0 ? 0 : left);
      if (_left == 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _note = null;
    });
    String note;
    var wait = 0;
    try {
      wait = await widget.onResend();
      note = 'Đã gửi mã mới. Mã cũ không dùng được nữa.';
    } on ApiException catch (e) {
      note = e.message;
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _note = note;
      _countFrom(wait);
    });
  }

  String get _wait => _left <= 60 ? '$_left giây' : '${(_left / 60).ceil()} phút';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Transform.translate(
        offset: const Offset(-8, 0),
        child: LinkButton(_left > 0 ? 'Gửi lại mã sau $_wait' : 'Gửi lại mã', onPressed: _left > 0 || _sending ? null : _resend),
      ),
      if (_note != null) Semantics(liveRegion: true, child: Text(_note!, style: AppText.small)),
    ],
  );
}
