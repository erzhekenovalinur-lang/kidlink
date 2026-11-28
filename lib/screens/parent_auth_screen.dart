import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/ui.dart';

/// Экран «Регистрация» (и вход) родителя.
class ParentAuthScreen extends StatefulWidget {
  const ParentAuthScreen({super.key});

  @override
  State<ParentAuthScreen> createState() => _ParentAuthScreenState();
}

class _ParentAuthScreenState extends State<ParentAuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = true;
  bool _agree = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  String _msg(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Некорректный email';
      case 'weak-password':
        return 'Пароль слишком простой (минимум 6 символов)';
      case 'email-already-in-use':
        return 'Этот email уже зарегистрирован. Нажмите «Войти».';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Неверный email или пароль';
      case 'network-request-failed':
        return 'Нет интернета';
      case 'operation-not-allowed':
        return 'В Firebase не включён вход по email/паролю';
      default:
        return 'Ошибка: $code';
    }
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Введите email и пароль');
      return;
    }
    if (_register && !_agree) {
      setState(() => _error = 'Подтвердите, что вы законный представитель');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        final cred =
            await auth.createUserWithEmailAndPassword(email: email, password: pass);
        try {
          await cred.user?.sendEmailVerification();
        } catch (_) {
          // Письмо можно отправить повторно на следующем экране.
        }
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _msg(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _segment(String label, bool selected, VoidCallback onTap) {
    final p = context.kid;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: _busy ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? p.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              boxShadow: selected ? [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 8, offset: const Offset(0, 2))] : null,
            ),
            child: Text(label,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: selected ? p.fg : p.muted)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      appBar: AppBar(),
      body: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          children: [
            PageHero(
              icon: Icons.person_rounded,
              title: _register ? 'Аккаунт родителя' : 'С возвращением',
              subtitle: _register
                  ? 'Регистрация занимает минуту. Потом привяжете телефон ребёнка по коду.'
                  : 'Войдите, чтобы видеть события и статус телефона ребёнка.',
              center: false,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(999)),
              child: Row(children: [
                _segment('Регистрация', _register, () => setState(() { _register = true; _error = null; })),
                _segment('Вход', !_register, () => setState(() { _register = false; _error = null; })),
              ]),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _pass,
              obscureText: true,
              autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
              onSubmitted: (_) => _busy ? null : _submit(),
              decoration: InputDecoration(
                labelText: 'Пароль',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                helperText: _register ? 'Минимум 6 символов' : null,
              ),
            ),
            const SizedBox(height: 12),
            if (_register)
              Material(
                color: p.surface2,
                borderRadius: BorderRadius.circular(18),
                child: CheckboxListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _agree,
                  activeColor: p.brand,
                  onChanged: (v) => setState(() => _agree = v ?? false),
                  title: const Text(
                      'Я законный представитель ребёнка и понимаю: сеанс возможен только с согласия, звук не записывается.',
                      style: TextStyle(fontSize: 14, height: 1.4)),
                ),
              ),
            if (_error != null) ErrorText(_error!),
            const SizedBox(height: 16),
            BigButton(
              label: _busy ? 'Подождите…' : (_register ? 'Создать аккаунт' : 'Войти'),
              icon: _register ? Icons.arrow_forward_rounded : Icons.login_rounded,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
