import 'package:material_ui/material_ui.dart';

import '../../data/session.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/tokens.dart';
import 'resend_button.dart';

class VerifyPage extends StatefulWidget {
  const VerifyPage({super.key, required this.session, required this.email, required this.password, this.resendIn = 0});

  final Session session;
  final String email;
  final String password;
  final int resendIn;

  @override
  State<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<VerifyPage> with FormSubmit {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() => submit({'code': checkCode(_code.text)}, () => widget.session.verifyEmail(email: widget.email, password: widget.password, code: _code.text));

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Xác minh email',
    action: PrimaryButton('Xác minh', busy: busy, onPressed: _verify),
    children: [
      ...formErrorBox,
      CodeSentText(email: widget.email),
      const SizedBox(height: 16),
      CodeField(controller: _code, error: errors['code'], onChanged: (_) => clearError('code'), onSubmitted: (_) => _verify()),
      ResendButton(resendIn: widget.resendIn, onResend: () => widget.session.resendCode(widget.email, forReset: false)),
    ],
  );
}

class CodeSentText extends StatelessWidget {
  const CodeSentText({super.key, required this.email, this.maybe = false});

  final String email;

  /// Chưa chắc email có tài khoản (quên mật khẩu): nói rõ để ai gõ nhầm còn biết.
  final bool maybe;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: maybe ? 'Nếu email này có tài khoản, mã đã gửi tới ' : 'Mã đã gửi tới '),
        TextSpan(text: email, style: const TextStyle(fontWeight: FontWeight.w700)),
        const TextSpan(text: '. Mã dùng được trong 15 phút.'),
      ],
    ),
    style: AppText.body,
  );
}
