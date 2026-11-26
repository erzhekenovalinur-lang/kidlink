'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState, type FormEvent } from 'react';
import { createUserWithEmailAndPassword, sendEmailVerification, signInWithEmailAndPassword } from 'firebase/auth';
import { auth } from '@/lib/firebase';

const ERRORS: Record<string, string> = {
  'auth/invalid-credential': 'Неверная почта или пароль.',
  'auth/email-already-in-use': 'Эта почта уже зарегистрирована.',
  'auth/weak-password': 'Пароль слишком простой (минимум 6 символов).',
  'auth/invalid-email': 'Некорректная почта.',
  'auth/too-many-requests': 'Слишком много попыток. Подождите немного.',
};

export default function Login() {
  const router = useRouter();
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const [email, setEmail] = useState('');
  const [pass, setPass] = useState('');
  const [guardian, setGuardian] = useState(false);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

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

  return (
    <main className="wrap">
      <h1>{mode === 'in' ? 'Вход для родителей' : 'Регистрация родителя'}</h1>
      <form onSubmit={submit}>
        <label htmlFor="email">Почта</label>
        <input id="email" type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
        <label htmlFor="pass">Пароль</label>
        <input id="pass" type="password" autoComplete={mode === 'in' ? 'current-password' : 'new-password'} required minLength={6} value={pass} onChange={(e) => setPass(e.target.value)} />
        {mode === 'up' && (
          <label style={{ fontWeight: 400 }}>
            <input type="checkbox" style={{ width: 'auto', minHeight: 0, marginRight: 8 }} checked={guardian} onChange={(e) => setGuardian(e.target.checked)} />
            Я родитель или законный представитель ребёнка и согласен(на) с <Link href="/privacy/">политикой приватности</Link>
          </label>
        )}
        {err && <p className="err" role="alert">{err}</p>}
        <div className="row">
          <button type="submit" disabled={busy}>{mode === 'in' ? 'Войти' : 'Зарегистрироваться'}</button>
          <button type="button" className="ghost" onClick={() => { setMode(mode === 'in' ? 'up' : 'in'); setErr(''); }}>
            {mode === 'in' ? 'Создать аккаунт' : 'У меня уже есть аккаунт'}
          </button>
        </div>
      </form>
    </main>
  );
}
