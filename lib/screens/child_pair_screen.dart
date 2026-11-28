import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Экран «Подключение устройства» (сторона ребёнка).
class ChildPairScreen extends StatefulWidget {
  const ChildPairScreen({super.key});

  @override
  State<ChildPairScreen> createState() => _ChildPairScreenState();
}

class _ChildPairScreenState extends State<ChildPairScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Repo.claimPairing(_code.text);
      // AuthGate / ChildDashboard сами увидят появившуюся связь.
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final u = FirebaseAuth.instance.currentUser;
    try {
      await u?.delete();
    } catch (_) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Scaffold(
      appBar: AppBar(title: const Text('Привязка к родителю')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          const Center(child: ToneIcon(Icons.link_rounded, tone: Tone.brand, size: 88)),
          const SizedBox(height: 24),
          const Text('Введите код от родителя',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(
            'Попросите родителя показать код: на сайте KidLink это «Привязать телефон», '
            'в приложении — «Добавить ребёнка». Введите код здесь.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, height: 1.4, color: p.muted),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            textAlign: TextAlign.center,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 34, letterSpacing: 8, fontWeight: FontWeight.w800, fontFamily: 'monospace'),
            decoration: InputDecoration(
              hintText: 'КОД',
              hintStyle: TextStyle(color: p.muted.withValues(alpha: .5), letterSpacing: 8),
              contentPadding: const EdgeInsets.symmetric(vertical: 22),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Icon(Icons.error_outline_rounded, color: p.danger, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(_error!, style: TextStyle(color: p.danger, fontSize: 16, fontWeight: FontWeight.w600))),
              ]),
            ),
          const SizedBox(height: 4),
          BigButton(label: 'Привязать', icon: Icons.link_rounded, onPressed: _busy ? null : _claim),
          const SizedBox(height: 12),
          BigButton(label: 'Назад', outlined: true, onPressed: _busy ? null : _cancel),
          const SizedBox(height: 28),
          const InfoNote(
            icon: Icons.lock_outline_rounded,
            text: 'После привязки родитель увидит только события (например, «крик, 16:42»). '
                'Звук не записывается и не отправляется.',
          ),
        ],
      ),
    );
  }
}
