'use client';

import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { deleteUser, signOut } from 'firebase/auth';
import Shell from '@/components/Shell';
import { auth } from '@/lib/firebase';
import { useAuth } from '@/lib/auth';
import { deleteParentData } from '@/lib/repo';

export default function Settings() {
  const { user } = useAuth();
  const router = useRouter();
  const [err, setErr] = useState('');

  async function remove() {
    if (!user || !confirm('Удалить аккаунт и все данные (привязки, события, историю)? Это нельзя отменить.')) return;
    try {
      await deleteParentData(user.uid);
      await deleteUser(user);
      router.replace('/login/');
    } catch (ex) {
      const code = (ex as { code?: string }).code;
      setErr(code === 'auth/requires-recent-login'
        ? 'Для удаления нужен свежий вход: выйдите, войдите снова и повторите.'
        : `Не удалось удалить: ${code ?? String(ex)}`);
    }
  }

  return (
    <Shell title="Настройки">
      <div className="card">
        <p>Вы вошли как <b>{user?.email}</b></p>
        <div className="row"><button className="ghost" onClick={() => signOut(auth).then(() => router.replace('/login/'))}>Выйти</button></div>
      </div>
      <div className="card">
        <h2>Данные</h2>
        <p className="muted">События хранятся 30 дней, затем должны удаляться автоматически (политика TTL по полю expireAt, см. README).</p>
        <button className="danger" onClick={remove}>Удалить аккаунт и данные</button>
        {err && <p className="err" role="alert">{err}</p>}
      </div>
    </Shell>
  );
}
