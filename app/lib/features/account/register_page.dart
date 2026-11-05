import 'package:material_ui/material_ui.dart';

import '../../data/session.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import 'verify_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.session});

  final Session session;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> with FormSubmit {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _register() => submit(
    {
      'name': checkFilled(_name.text, 'Nhập tên để người nhà nhận ra bạn'),
      'email': checkEmail(_email.text),
      'password': checkNewPassword(_password.text),
    },
    () async {
      final (email, password) = (_email.text.trim(), _password.text);
      final wait = await widget.session.register(name: _name.text, email: email, password: password);
      if (!mounted) return;
      // Không thay màn này: gõ nhầm email thì bấm quay lại là sửa được.
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => VerifyPage(session: widget.session, email: email, password: password, resendIn: wait)),
      );
    },
  );

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Tạo tài khoản',
    action: PrimaryButton('Đăng ký', busy: busy, onPressed: _register),
    children: [
      ...formErrorBox,
      LabeledField(
        label: 'Tên của bạn',
        hint: 'Tên người nhà hay gọi',
        controller: _name,
        error: errors['name'],
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.words,
        autofillHints: const [AutofillHints.name],
        onChanged: (_) => clearError('name'),
      ),
      const SizedBox(height: 18),
      LabeledField(
        label: 'Email',
        hint: 'ten@gmail.com',
        controller: _email,
        error: errors['email'],
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        onChanged: (_) => clearError('email'),
      ),
      PasswordField(
        label: 'Mật khẩu',
        helper: 'Ít nhất 8 ký tự',
        isNew: true,
        controller: _password,
        error: errors['password'],
        onChanged: (_) => clearError('password'),
        onSubmitted: (_) => _register(),
      ),
    ],
  );
}
