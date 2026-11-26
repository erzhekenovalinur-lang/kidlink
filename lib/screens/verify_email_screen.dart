import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/auth_refresh.dart';
import '../core/ui.dart';

/// Родитель не может создавать коды привязки и запросы, пока не подтвердил email:
/// иначе любой мог бы зарегистрироваться на чужой адрес.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _busy = false;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _cooldown > 0) return;
    try {
      await user.sendEmailVerification();
      if (mounted) toast(context, 'Письмо отправлено. Проверьте почту и папку «Спам».');
      setState(() => _cooldown = 60);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return t.cancel();
        setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
        if (_cooldown == 0) t.cancel();
      });
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        toast(context, e.code == 'too-many-requests'
            ? 'Слишком много попыток. Подождите немного.'
            : 'Ошибка: ${e.code}');
      }
    }
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      await user?.reload();
      // Обновляем токен: правила Firestore смотрят на email_verified в нём.
      await FirebaseAuth.instance.currentUser?.getIdToken(true);
      if (FirebaseAuth.instance.currentUser?.emailVerified != true) {
        if (mounted) toast(context, 'Email пока не подтверждён.');
      }
      authRefresh.value++;
    } on FirebaseAuthException catch (e) {
      if (mounted) toast(context, 'Ошибка: ${e.code}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Подтвердите email')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          StatusBanner(
            icon: Icons.mark_email_unread,
            title: 'Нужно подтвердить почту',
            subtitle: 'Мы отправили письмо на $email. Откройте ссылку в письме.',
            color: Colors.orange,
          ),
          const SizedBox(height: 24),
          BigButton(
            label: 'Я подтвердил(а)',
            icon: Icons.check,
            onPressed: _busy ? null : _check,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: _cooldown > 0 ? 'Повторно через $_cooldown с' : 'Отправить письмо ещё раз',
            outlined: true,
            onPressed: _cooldown > 0 ? null : _resend,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Выйти',
            outlined: true,
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
          const SizedBox(height: 16),
          const Text(
            'Это нужно, чтобы чужой человек не смог зарегистрироваться на вашу почту '
            'и привязать к себе телефон ребёнка.',
            style: TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
