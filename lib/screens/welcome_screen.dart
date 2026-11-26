import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/ui.dart';
import 'parent_auth_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _busy = false;

  Future<void> _childMode() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Телефон ребёнка'),
        content: const Text(
          'Звук с микрофона можно передавать только после привязки к родителю '
          'и только когда ребёнок (или законный представитель) принимает запрос.\n\n'
          'Во время сеанса виден индикатор «Микрофон включён», а сеанс можно '
          'завершить в любой момент. Аудио не записывается.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Понятно')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.signInAnonymously();
    } catch (e) {
      if (mounted) toast(context, 'Ошибка: ${errText(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.favorite_rounded, size: 96, color: scheme.primary),
              const SizedBox(height: 16),
              const Text('KidLink',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Спокойная связь родителя и ребёнка.\nВсё прозрачно и только с согласия.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18),
              ),
              const Spacer(),
              BigButton(
                label: 'Я родитель',
                icon: Icons.person,
                onPressed: _busy
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ParentAuthScreen())),
              ),
              const SizedBox(height: 16),
              BigButton(
                label: 'Это телефон ребёнка',
                icon: Icons.child_care,
                outlined: true,
                onPressed: _busy ? null : _childMode,
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
