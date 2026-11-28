'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, useState, type FormEvent } from 'react';
import { createUserWithEmailAndPassword, sendEmailVerification, signInWithEmailAndPassword } from 'firebase/auth';
import Brand from '@/components/Brand';
import Icon from '@/components/Icon';
import { auth } from '@/lib/firebase';

const ERRORS: Record<string, string> = {
  'auth/invalid-credential': 'Неверная почта или пароль.',
  'auth/email-already-in-use': 'Эта почта уже зарегистрирована. Попробуйте войти.',
  'auth/weak-password': 'Пароль слишком простой (минимум 6 символов).',
  'auth/invalid-email': 'Некорректная почта.',
  'auth/too-many-requests': 'Слишком много попыток. Подождите немного.',
  'auth/network-request-failed': 'Нет связи с сервером. Проверьте интернет.',
};

export default function Login() {
  const router = useRouter();
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const [email, setEmail] = useState('');
  const [pass, setPass] = useState('');
  const [guardian, setGuardian] = useState(false);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  // /login/?mode=up открывает сразу регистрацию (ссылки с лендинга).
  useEffect(() => {
    if (new URLSearchParams(window.location.search).get('mode') === 'up') setMode('up');
  }, []);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setErr('');
    if (mode === 'up' && !guardian) { setErr('Подтвердите, что вы родитель или законный представитель.'); return; }
    setBusy(true);
    try {
      if (mode === 'up') {
        const cred = await createUserWithEmailAndPassword(auth, email.trim(), pass);
        await sendEmailVerification(cred.user).catch(() => undefined);
      } else {
        await signInWithEmailAndPassword(auth, email.trim(), pass);
      }
      router.replace('/dashboard/');
    } catch (ex) {
      const code = (ex as { code?: string }).code ?? '';
      setErr(ERRORS[code] ?? `Ошибка: ${code || 'неизвестная'}`);
    } finally { setBusy(false); }
  }

  const switchTo = (m: 'in' | 'up') => { setMode(m); setErr(''); };

  return (
    <div className="auth">
      <section className="pane art" aria-hidden="true">
        <span className="blob" style={{ width: 420, height: 420, right: -140, top: -120 }} />
        <span className="blob" style={{ width: 260, height: 260, left: -80, bottom: -60 }} />
        <div style={{ position: 'relative', maxWidth: 460 }}>
          <div className="ico lg" style={{ background: 'rgba(255,255,255,.16)', marginBottom: 28 }}><Icon name="heart" size={30} /></div>
          <h1 style={{ fontSize: 40 }}>Спокойствие родителя без слежки за ребёнком</h1>
          <p style={{ fontSize: 18 }}>Телефон ребёнка сам замечает опасные звуки и сообщает вам. Звук не записывается и не покидает телефон.</p>
          <div className="stack" style={{ marginTop: 32 }}>
            {['Ребёнок всегда видит, что мониторинг включён', 'Вам приходит только событие и время', 'Удаление всех данных одной кнопкой'].map((t) => (
              <div key={t} style={{ display: 'flex', gap: 12, alignItems: 'center', fontWeight: 700 }}><Icon name="check" />{t}</div>
            ))}
          </div>
        </div>
      </section>

      <section className="pane">
        <div className="narrow" style={{ width: '100%' }}>
          <Brand />
          <h1 style={{ marginTop: 32 }}>{mode === 'in' ? 'С возвращением' : 'Аккаунт родителя'}</h1>
          <p className="muted">{mode === 'in' ? 'Войдите, чтобы увидеть события и статус телефона ребёнка.' : 'Регистрация занимает минуту. Потом привяжете телефон ребёнка по коду.'}</p>

          <div className="seg" role="group" aria-label="Режим">
            <button type="button" aria-pressed={mode === 'in'} onClick={() => switchTo('in')}>Вход</button>
            <button type="button" aria-pressed={mode === 'up'} onClick={() => switchTo('up')}>Регистрация</button>
          </div>

          <form onSubmit={submit}>
            <label htmlFor="email">Почта</label>
            <input id="email" type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
            <label htmlFor="pass">Пароль</label>
            <input id="pass" type="password" autoComplete={mode === 'in' ? 'current-password' : 'new-password'} required minLength={6}
              value={pass} onChange={(e) => setPass(e.target.value)} />
            {mode === 'up' && <p className="hint">Минимум 6 символов.</p>}
            {mode === 'up' && (
              <label className="check" style={{ marginTop: 20 }}>
                <input type="checkbox" checked={guardian} onChange={(e) => setGuardian(e.target.checked)} />
                <span>Я родитель или законный представитель ребёнка и согласен(на) с <Link href="/privacy/">политикой приватности</Link></span>
              </label>
            )}
            {err && <p className="err" role="alert" style={{ marginTop: 16 }}>{err}</p>}
            <button type="submit" className="lg" disabled={busy} style={{ width: '100%', marginTop: 24 }}>
              {busy ? 'Подождите…' : mode === 'in' ? 'Войти' : 'Создать аккаунт'}
            </button>
          </form>
          <p className="muted small center" style={{ marginTop: 24 }}><Link href="/">← На главную</Link></p>
        </div>
      </section>
    </div>
  );
}
