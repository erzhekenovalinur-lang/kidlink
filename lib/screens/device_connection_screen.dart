import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/ui.dart';
import '../services/repo.dart';

/// Экран «Подключение устройства» (сторона родителя).
class DeviceConnectionScreen extends StatefulWidget {
  const DeviceConnectionScreen({super.key});

  @override
  State<DeviceConnectionScreen> createState() => _DeviceConnectionScreenState();
}

class _DeviceConnectionScreenState extends State<DeviceConnectionScreen> {
  final _name = TextEditingController();
  String? _code;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      toast(context, 'Введите имя или псевдоним');
      return;
    }
    setState(() => _busy = true);
    try {
      final code = await Repo.createPairing(n);
      if (mounted) setState(() => _code = code);
    } catch (e) {
      if (mounted) toast(context, 'Ошибка: ${errText(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Подключение устройства')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: _code == null ? _stepName() : _stepCode(_code!),
      ),
    );
  }

  List<Widget> _stepName() => [
        const Text('1. Как назвать профиль ребёнка?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Имя или псевдоним',
            helperText: 'Лучше псевдоним, настоящие данные не нужны',
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          label: 'Создать код',
          icon: Icons.key,
          onPressed: _busy ? null : _create,
        ),
      ];

  List<Widget> _stepCode(String code) => [
        const Text('2. Введите этот код на телефоне ребёнка',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text('На телефоне ребёнка: «Это телефон ребёнка» → ввести код. Код действует 15 минут и работает один раз.'),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 28),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(24),
          ),
          child: SelectableText(
            code,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 44, fontWeight: FontWeight.w800, letterSpacing: 6),
          ),
        ),
        const SizedBox(height: 24),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: Repo.pairingStream(code),
          builder: (context, snap) {
            final linked = snap.data?.data()?['childUid'] != null;
            if (linked) {
              return Column(children: [
                const StatusBanner(
                  icon: Icons.check_circle,
                  title: 'Устройство подключено',
                  color: Colors.green,
                ),
                const SizedBox(height: 16),
                BigButton(
                    label: 'Готово',
                    onPressed: () => Navigator.pop(context)),
              ]);
            }
            return const StatusBanner(
              icon: Icons.hourglass_top,
              title: 'Ждём ввод кода…',
              color: Colors.blueGrey,
            );
          },
        ),
      ];
}
