import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/theme.dart';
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
      appBar: AppBar(title: const Text('Добавить ребёнка')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: _code == null ? _stepName() : _stepCode(_code!),
      ),
    );
  }

  Widget _stepDots(int step) {
    final p = context.kid;
    return Row(children: [
      for (var i = 1; i <= 2; i++) ...[
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: i <= step ? p.brand : p.surface2, shape: BoxShape.circle),
          child: Text('$i', style: TextStyle(fontWeight: FontWeight.w800, color: i <= step ? p.onBrand : p.muted)),
        ),
        if (i < 2) Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 8), color: step > 1 ? p.brand : p.line)),
      ],
    ]);
  }

  List<Widget> _stepName() => [
        _stepDots(1),
        const SizedBox(height: 28),
        const PageHero(
          icon: Icons.badge_rounded,
          title: 'Как назвать профиль ребёнка?',
          subtitle: 'Имя видно только вам. Лучше псевдоним: настоящие данные не нужны.',
          center: false,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _busy ? null : _create(),
          decoration: const InputDecoration(
            labelText: 'Имя или псевдоним',
            prefixIcon: Icon(Icons.child_care_rounded),
            helperText: 'Лучше псевдоним, настоящие данные не нужны',
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          label: _busy ? 'Создаём…' : 'Создать код',
          icon: Icons.key_rounded,
          onPressed: _busy ? null : _create,
        ),
      ];

  List<Widget> _stepCode(String code) {
    final p = context.kid;
    return [
      _stepDots(2),
      const SizedBox(height: 28),
      const Text('Введите этот код на телефоне ребёнка', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)),
      const SizedBox(height: 8),
      Text('На телефоне ребёнка: «Это телефон ребёнка» → ввести код. Код действует 15 минут и работает один раз.',
          style: TextStyle(fontSize: 15, height: 1.45, color: p.muted)),
      const SizedBox(height: 24),
      Semantics(
        label: 'Код ${code.split('').join(' ')}',
        child: ExcludeSemantics(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final ch in code.split(''))
                Container(
                  width: 36,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.line, width: 2),
                  ),
                  child: Text(ch, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
                ),
            ],
          ),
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
                icon: Icons.check_circle_rounded,
                title: 'Устройство подключено',
                subtitle: 'Теперь на телефоне ребёнка можно включить мониторинг.',
                color: Colors.green,
              ),
              const SizedBox(height: 16),
              BigButton(label: 'Готово', icon: Icons.check_rounded, onPressed: () => Navigator.pop(context)),
            ]);
          }
          return const StatusBanner(
            icon: Icons.hourglass_top_rounded,
            title: 'Ждём ввод кода…',
            subtitle: 'Экран обновится сам, как только телефон ребёнка введёт код.',
            color: Colors.blueGrey,
          );
        },
      ),
      const SizedBox(height: 20),
      const InfoNote(
        icon: Icons.visibility_outlined,
        text: 'Расскажите ребёнку, что делает KidLink и как его выключить. Доверие важнее любой технологии.',
      ),
    ];
  }
}
