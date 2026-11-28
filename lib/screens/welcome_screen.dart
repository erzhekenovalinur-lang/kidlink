import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/theme.dart';
import '../core/ui.dart';
import 'parent_auth_screen.dart';

class _Slide {
  const _Slide(this.icon, this.tone, this.title, this.text, this.points);
  final IconData icon;
  final Tone tone;
  final String title;
  final String text;
  final List<String> points;
}

const _slides = [
  _Slide(
    Icons.favorite_rounded,
    Tone.brand,
    'Слышит опасность.\nНе подслушивает.',
    'KidLink сам замечает крик, плач, звон стекла или сирену рядом с ребёнком и сообщает родителю.',
    ['Нейросеть работает прямо на телефоне', 'Родителю уходит только событие и время'],
  ),
  _Slide(
    Icons.lock_rounded,
    Tone.ok,
    'Звук остаётся\nна телефоне',
    'Запись не ведётся. Звук живёт в памяти около секунды и стирается. На сервер он не отправляется никогда.',
    ['Микрофон включается только здесь, на телефоне ребёнка', 'Пока он включён, это видно на экране и в шторке'],
  ),
  _Slide(
    Icons.handshake_rounded,
    Tone.accent,
    'Доверие важнее\nтехнологий',
    'Включайте мониторинг вместе с ребёнком и расскажите, как его выключить. Скрытого режима нет и не будет.',
    ['Выключить можно одним нажатием', 'KidLink помогает, но может ошибаться и не заменяет присмотр'],
  ),
];

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _busy = false;

  bool get _last => _page == _slides.length;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() => _pages.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  Future<void> _childMode() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Center(child: ToneIcon(Icons.child_care_rounded, tone: Tone.accent, size: 56)),
        title: const Text('Телефон ребёнка'),
        content: const Text(
          'Звук с микрофона можно передавать только после привязки к родителю '
          'и только когда ребёнок (или законный представитель) принимает запрос.\n\n'
          'Во время сеанса виден индикатор «Микрофон включён», а сеанс можно '
          'завершить в любой момент. Аудио не записывается.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Понятно')),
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
    final p = context.kid;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
              child: Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: p.brand, borderRadius: BorderRadius.circular(11)),
                  child: Icon(Icons.favorite_rounded, color: p.onBrand, size: 20),
                ),
                const SizedBox(width: 10),
                const Text('KidLink', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (!_last)
                  TextButton(
                    onPressed: () => _pages.animateToPage(_slides.length,
                        duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic),
                    child: const Text('Пропустить'),
                  ),
              ]),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final s in _slides) _SlideView(s),
                  _RolePage(busy: _busy, onChild: _childMode),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i <= _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? p.brand : p.line,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
                if (!_last) ...[
                  const SizedBox(height: 20),
                  BigButton(label: 'Дальше', icon: Icons.arrow_forward_rounded, onPressed: _next),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView(this.s);
  final _Slide s;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      children: [
        const SizedBox(height: 16),
        Center(
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(color: s.tone.bg(p), shape: BoxShape.circle),
            child: Center(
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(34)),
                child: Icon(s.icon, size: 56, color: s.tone.fg(p)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 36),
        Text(s.title, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
        const SizedBox(height: 14),
        Text(s.text, style: TextStyle(fontSize: 18, height: 1.45, color: p.muted)),
        const SizedBox(height: 22),
        for (final pt in s.points)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check_circle_rounded, color: p.ok, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text(pt, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35))),
            ]),
          ),
      ],
    );
  }
}

class _RolePage extends StatelessWidget {
  const _RolePage({required this.busy, required this.onChild});
  final bool busy;
  final VoidCallback onChild;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      children: [
        const Text('Кто будет\nпользоваться?', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.15)),
        const SizedBox(height: 10),
        Text('Выберите один раз для этого телефона.', style: TextStyle(fontSize: 17, color: p.muted)),
        const SizedBox(height: 28),
        _RoleCard(
          icon: Icons.person_rounded,
          tone: Tone.brand,
          title: 'Я родитель',
          text: 'Вход по почте. Привязка телефона ребёнка, события, живой звук по согласию.',
          onTap: busy
              ? null
              : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentAuthScreen())),
        ),
        const SizedBox(height: 14),
        _RoleCard(
          icon: Icons.child_care_rounded,
          tone: Tone.accent,
          title: 'Это телефон ребёнка',
          text: 'Без регистрации. Введёте код от родителя и включите мониторинг вместе.',
          onTap: busy ? null : onChild,
        ),
        if (busy) const Padding(padding: EdgeInsets.only(top: 20), child: Center(child: CircularProgressIndicator())),
        const SizedBox(height: 24),
        const InfoNote(
          text: 'KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком и может ошибаться.',
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.tone, required this.title, required this.text, required this.onTap});
  final IconData icon;
  final Tone tone;
  final String title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.kid;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: p.line, width: 1.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            ToneIcon(icon, tone: tone, size: 60),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: p.muted)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: p.muted, size: 28),
          ]),
        ),
      ),
    );
  }
}
