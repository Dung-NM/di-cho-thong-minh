import 'package:material_ui/material_ui.dart';

import '../../data/session.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/tokens.dart';
import 'resend_button.dart';
import 'verify_page.dart';

class ForgotPage extends StatefulWidget {
  const ForgotPage({super.key, required this.session, required this.email});

  final Session session;

  /// Email đã gõ ở màn đăng nhập, điền sẵn cho đỡ gõ lại.
  final String email;

  @override
  State<ForgotPage> createState() => _ForgotPageState();
}

class _ForgotPageState extends State<ForgotPage> with FormSubmit {
  late final _email = TextEditingController(text: widget.email);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() => submit({'email': checkEmail(_email.text)}, () async {
    final email = _email.text.trim();
    final wait = await widget.session.resendCode(email, forReset: true);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResetPage(session: widget.session, email: email, resendIn: wait)));
  });

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Quên mật khẩu',
    action: PrimaryButton('Gửi mã', busy: busy, onPressed: _send),
    children: [
      ...formErrorBox,
      Text('Nhập email bạn dùng để đăng ký. Mã đặt lại sẽ gửi tới đó.', style: AppText.body),
      const SizedBox(height: 16),
      LabeledField(
        label: 'Email',
        hint: 'ten@gmail.com',
        controller: _email,
        error: errors['email'],
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        onChanged: (_) => clearError('email'),
        onSubmitted: (_) => _send(),
      ),
    ],
  );
}

class ResetPage extends StatefulWidget {
  const ResetPage({super.key, required this.session, required this.email, required this.resendIn});

  final Session session;
  final String email;
  final int resendIn;

  @override
  State<ResetPage> createState() => _ResetPageState();
}

class _ResetPageState extends State<ResetPage> with FormSubmit {
  final _code = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _reset() => submit({'code': checkCode(_code.text), 'password': checkNewPassword(_password.text)}, () async {
    await widget.session.resetPassword(email: widget.email, code: _code.text, password: _password.text);
    if (!mounted) return;
    showToast(context, 'Đã đổi mật khẩu. Đăng nhập lại nhé.');
    Navigator.of(context).popUntil((route) => route.isFirst);
  });

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Đặt mật khẩu mới',
    action: PrimaryButton('Đổi mật khẩu', busy: busy, onPressed: _reset),
    children: [
      ...formErrorBox,
      CodeSentText(email: widget.email, maybe: true),
      const SizedBox(height: 16),
      CodeField(controller: _code, error: errors['code'], onChanged: (_) => clearError('code')),
      PasswordField(
        label: 'Mật khẩu mới',
        helper: 'Ít nhất 8 ký tự',
        isNew: true,
        controller: _password,
        error: errors['password'],
        onChanged: (_) => clearError('password'),
        onSubmitted: (_) => _reset(),
      ),
      ResendButton(resendIn: widget.resendIn, onResend: () => widget.session.resendCode(widget.email, forReset: true)),
    ],
  );
}
