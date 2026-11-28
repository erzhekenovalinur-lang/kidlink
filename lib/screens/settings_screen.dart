import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import '../services/child_controller.dart';
import '../services/repo.dart';
import '../services/sound_monitor.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  bool get _isChild => FirebaseAuth.instance.currentUser?.isAnonymous ?? false;

  Future<bool> _confirm(BuildContext context, String title, String text, String ok) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _signOut(BuildContext context) async {
    final ok = await _confirm(
      context,
      'Выйти?',
      _isChild
          ? 'Телефон ребёнка будет отвязан, потребуется новая привязка.'
          : 'Вы выйдете из аккаунта.',
      'Выйти',
    );
    if (!ok) return;
    if (_isChild) {
      await ChildController.instance.stopReady();
      await MonitorController.instance.stop();
    }
    await FirebaseAuth.instance.signOut();
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await _confirm(
      context,
      'Удалить аккаунт?',
      'Будут удалены привязки, история и данные устройства. Это нельзя отменить.',
      'Удалить',
    );
    if (!ok) return;
    try {
      if (_isChild) {
        await ChildController.instance.stopReady();
        await MonitorController.instance.stop();
      }
      await Repo.deleteMyData();
      await FirebaseAuth.instance.currentUser!.delete();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      toast(
        context,
        e.code == 'requires-recent-login'
            ? 'Для удаления войдите заново и повторите'
            : 'Ошибка: ${e.code}',
      );
    } catch (e) {
      if (context.mounted) toast(context, 'Ошибка: ${errText(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                ToneIcon(_isChild ? Icons.child_care_rounded : Icons.person_rounded,
                    tone: _isChild ? Tone.accent : Tone.brand, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_isChild ? 'Телефон ребёнка' : 'Аккаунт родителя',
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    Text(_isChild ? 'Без регистрации, привязан к родителю' : (user?.email ?? ''),
                        overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: p.muted)),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Приватность',
            icon: Icons.lock_rounded,
            tone: Tone.ok,
            children: [
              for (final t in const [
                'Звук не записывается и не хранится.',
                'Мониторинг звуков анализирует звук только на телефоне ребёнка, родителю уходит название события и время (хранится 30 дней).',
                'При живом прослушивании звук идёт напрямую между телефонами; на сервер на время сеанса попадают '
                    'технические данные соединения (сетевые адреса), после сеанса они удаляются. Остаются время и статус сеанса.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.check_circle_rounded, size: 20, color: p.ok),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t, style: const TextStyle(fontSize: 14, height: 1.45))),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 14),
          BigButton(label: 'Выйти', icon: Icons.logout_rounded, outlined: true, onPressed: () => _signOut(context)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.dangerSoft,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Удалить аккаунт', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.danger)),
              const SizedBox(height: 6),
              const Text('Будут удалены привязки, история и данные устройства. Это нельзя отменить.',
                  style: TextStyle(fontSize: 14, height: 1.4)),
              const SizedBox(height: 14),
              BigButton(label: 'Удалить аккаунт', icon: Icons.delete_outline_rounded, danger: true, onPressed: () => _delete(context)),
            ]),
          ),
        ],
      ),
    );
  }
}
