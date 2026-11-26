import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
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
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: Text(_isChild ? 'Телефон ребёнка' : (user?.email ?? 'Родитель')),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.privacy_tip),
            title: Text('Приватность'),
            subtitle: Text(
                'Звук не записывается и не хранится. Мониторинг звуков анализирует звук только '
                'на телефоне ребёнка, родителю уходит название события и время (хранится 30 дней). '
                'При живом прослушивании звук идёт напрямую между телефонами; на сервер на время '
                'сеанса попадают технические данные соединения (сетевые адреса), после сеанса они '
                'удаляются. Остаются время и статус сеанса.'),
          ),
          const Divider(),
          const SizedBox(height: 16),
          BigButton(label: 'Выйти', outlined: true, onPressed: () => _signOut(context)),
          const SizedBox(height: 16),
          BigButton(label: 'Удалить аккаунт', danger: true, onPressed: () => _delete(context)),
        ],
      ),
    );
  }
}
