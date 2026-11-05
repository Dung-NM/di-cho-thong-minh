import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/session.dart';
import '../../ui/awning.dart';
import '../../ui/buttons.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/overlays.dart';
import '../../ui/tokens.dart';
import 'forgot_page.dart';
import 'register_page.dart';
import 'verify_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.session});

  final Session session;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with FormSubmit {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    showNoticeAfterBuild(this, widget.session);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() => submit({'email': checkEmail(_email.text), 'password': _password.text.isEmpty ? 'Nhập mật khẩu' : null}, () async {
    try {
      await widget.session.login(_email.text, _password.text);
    } on ApiException catch (e) {
      if (e.code != 'unverified') rethrow;
      if (mounted) _open(VerifyPage(session: widget.session, email: _email.text.trim(), password: _password.text));
    }
  });

  void _open(Widget page) {
    // Bỏ chọn ô trước khi đi, để lúc quay về bàn phím không tự bật lên che lời báo.
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AutofillGroup(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const Awning(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text('Đi chợ thông minh', style: AppText.appName)),
                const SizedBox(height: 4),
                Text('Biết nhà còn gì, cần mua gì', style: AppText.body.copyWith(color: AppColors.muted)),
                const SizedBox(height: 18),
                ...formErrorBox,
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
                PasswordField(label: 'Mật khẩu', controller: _password, error: errors['password'], onChanged: (_) => clearError('password'), onSubmitted: (_) => _login()),
                Align(
                  alignment: Alignment.centerRight,
                  child: Transform.translate(
                    offset: const Offset(8, 0),
                    child: LinkButton('Quên mật khẩu?', onPressed: () => _open(ForgotPage(session: widget.session, email: _email.text.trim()))),
                  ),
                ),
                const SizedBox(height: 8),
                PrimaryButton('Đăng nhập', busy: busy, onPressed: _login),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Chưa có tài khoản?', style: AppText.label.copyWith(fontWeight: FontWeight.w400)),
                    LinkButton('Đăng ký', onPressed: () => _open(RegisterPage(session: widget.session))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Hiện lời báo còn chờ của phiên (ví dụ vừa bị xóa khỏi gia đình) khi màn gốc vừa mở.
void showNoticeAfterBuild(State state, Session session) => WidgetsBinding.instance.addPostFrameCallback((_) {
  if (!state.mounted) return;
  final notice = session.takeNotice();
  if (notice != null) showToast(state.context, notice);
});
