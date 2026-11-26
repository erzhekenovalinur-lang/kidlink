'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, type ReactNode } from 'react';
import { reload, sendEmailVerification, signOut } from 'firebase/auth';
import { auth } from '@/lib/firebase';
import { useAuth } from '@/lib/auth';
import { useState } from 'react';

/** Страница для вошедшего родителя с подтверждённой почтой. */
export default function Shell({ title, children }: { title: string; children: ReactNode }) {
  const { user, loading, refresh } = useAuth();
  const router = useRouter();
  const [msg, setMsg] = useState('');

  useEffect(() => {
    if (!loading && !user) router.replace('/login/');
  }, [loading, user, router]);

  if (loading || !user) return <main className="wrap"><p>Загрузка…</p></main>;

  if (!user.emailVerified) {
    return (
      <main className="wrap">
        <h1>Подтвердите email</h1>
        <p>Мы отправили письмо на <b>{user.email}</b>. Пока адрес не подтверждён, привязать ребёнка нельзя.</p>
        <div className="row">
          <button onClick={async () => {
            await reload(user); await user.getIdToken(true); refresh();
            setMsg(user.emailVerified ? '' : 'Email пока не подтверждён.');
          }}>Я подтвердил(а)</button>
          <button className="ghost" onClick={async () => {
            try { await sendEmailVerification(user); setMsg('Письмо отправлено.'); }
            catch { setMsg('Слишком частые запросы, подождите.'); }
          }}>Отправить ещё раз</button>
          <button className="ghost" onClick={() => signOut(auth)}>Выйти</button>
        </div>
        {msg && <p role="status">{msg}</p>}
      </main>
    );
  }

  return (
    <>
      <header className="bar">
        <strong>KidLink</strong>
        <nav aria-label="Основное меню">
          <Link href="/dashboard/">Кабинет</Link>
          <Link href="/events/">События</Link>
          <Link href="/pair/">Привязать</Link>
          <Link href="/settings/">Настройки</Link>
        </nav>
      </header>
      <main className="wrap"><h1>{title}</h1>{children}</main>
    </>
  );
}
