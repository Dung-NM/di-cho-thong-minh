import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_client.dart';
import 'headers.dart';
import 'panels.dart';
import 'tab_page.dart';

final _email = RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$');

String? checkEmail(String text) => _email.hasMatch(text.trim()) ? null : 'Email chưa đúng, ví dụ ten@gmail.com';
String? checkNewPassword(String text) => text.characters.length >= 8 ? null : 'Mật khẩu cần ít nhất 8 ký tự';
String? checkCode(String text) => text.length == 6 ? null : 'Mã gồm 6 chữ số';
String? checkFilled(String text, String message) => text.trim().isEmpty ? message : null;

/// Gửi một biểu mẫu: kiểm tra ô, khóa nút trong lúc chờ, đặt lỗi về đúng ô.
mixin FormSubmit<T extends StatefulWidget> on State<T> {
  bool busy = false;
  Map<String, String> errors = const {};

  /// Lỗi không thuộc ô nào, ví dụ mất mạng.
  String? formError;

  /// Gõ lại thì lỗi của ô đó biến mất.
  void clearError(String field) {
    if (errors.containsKey(field)) setState(() => errors = {...errors}..remove(field));
  }

  /// [check] là tên ô như máy chủ gọi và lỗi của nó, null là đạt.
  Future<void> submit(Map<String, String?> check, Future<void> Function() run) async {
    if (busy) return;
    final bad = {for (final MapEntry(:key, :value) in check.entries) key: ?value};
    setState(() {
      errors = bad;
      formError = null;
      busy = bad.isEmpty;
    });
    if (bad.isNotEmpty) return;
    try {
      await run();
    } on ApiException catch (e) {
      if (mounted) setState(() => check.containsKey(e.field) ? errors = {e.field!: e.message} : formError = e.message);
    } finally {
      // Đã đóng biểu mẫu thì giữ nút khóa, kẻo lần bấm thừa lúc bảng đang trượt xuống lại gửi thêm một lần.
      if (mounted && (ModalRoute.of(context)?.isActive ?? true)) setState(() => busy = false);
    }
  }

  /// Khung lỗi chung, đặt trên cùng biểu mẫu.
  List<Widget> get formErrorBox => [
    if (formError != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: NoteBox(icon: LucideIcons.circleAlert, text: formError!)),
  ];
}

/// Màn biểu mẫu: đầu trang, nội dung cuộn được, nút chính luôn nằm trên bàn phím.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.title, this.subtitle, required this.children, required this.action, this.controller});

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget action;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        PageHeader(title, subtitle: subtitle),
        Expanded(
          child: AutofillGroup(
            child: ListView(controller: controller, padding: const EdgeInsets.fromLTRB(16, 20, 16, 24), children: children),
          ),
        ),
        BottomAction(child: SafeArea(top: false, child: action)),
      ],
    ),
  );
}
