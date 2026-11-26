import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('Привязка к родителю')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Попросите родителя открыть «Добавить ребёнка» и показать код. Введите его здесь.',
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32, letterSpacing: 6, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(hintText: 'КОД'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16)),
            ),
          BigButton(label: 'Привязать', icon: Icons.link, onPressed: _busy ? null : _claim),
          const SizedBox(height: 16),
          BigButton(label: 'Назад', outlined: true, onPressed: _busy ? null : _cancel),
        ],
      ),
    );
  }
}
