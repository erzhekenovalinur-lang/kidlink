import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_register ? 'Регистрация' : 'Вход')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pass,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Пароль'),
          ),
          const SizedBox(height: 16),
          if (_register)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _agree,
              onChanged: (v) => setState(() => _agree = v ?? false),
              title: const Text(
                  'Я законный представитель ребёнка и понимаю: сеанс возможен только с согласия, звук не записывается.'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error, fontSize: 16)),
            ),
          const SizedBox(height: 8),
          BigButton(
            label: _register ? 'Зарегистрироваться' : 'Войти',
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _busy ? null : () => setState(() => _register = !_register),
            child: Text(_register ? 'Уже есть аккаунт? Войти' : 'Нет аккаунта? Зарегистрироваться'),
          ),
        ],
      ),
    );
  }
}
