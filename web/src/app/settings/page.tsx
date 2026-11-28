'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { deleteUser, signOut } from 'firebase/auth';
import Icon from '@/components/Icon';
import Shell from '@/components/Shell';
import { auth } from '@/lib/firebase';
import { useAuth } from '@/lib/auth';
import { deleteParentData } from '@/lib/repo';

export default function Settings() {
  const { user } = useAuth();
  const router = useRouter();
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  async function remove() {
    if (!user || !confirm('Удалить аккаунт и все данные (привязки, события, историю)? Это нельзя отменить.')) return;
    setBusy(true);
    try {
      await deleteParentData(user.uid);
      await deleteUser(user);
      router.replace('/');
    } catch (ex) {
      const code = (ex as { code?: string }).code;
      setErr(code === 'auth/requires-recent-login'
        ? 'Для удаления нужен свежий вход: выйдите, войдите снова и повторите.'
        : `Не удалось удалить: ${code ?? String(ex)}`);
    } finally { setBusy(false); }
  }

  return (
    <Shell title="Настройки">
      <div className="stack" style={{ maxWidth: 720 }}>
        <div className="card">
          <div className="card-head">
            <div style={{ display: 'flex', gap: 14, alignItems: 'center', minWidth: 0 }}>
              <span className="ico lg tone-brand"><Icon name="user" size={26} /></span>
              <div style={{ minWidth: 0 }}>
                <h2 style={{ margin: 0 }}>Аккаунт</h2>
                <span className="muted" style={{ overflowWrap: 'anywhere' }}>{user?.email}</span>
              </div>
            </div>
            <span className="pill tone-ok"><Icon name="check" size={16} />Почта подтверждена</span>
          </div>
          <button className="ghost" onClick={() => signOut(auth).then(() => router.replace('/'))}><Icon name="logout" size={18} />Выйти</button>
        </div>

        <div className="card">
          <div style={{ display: 'flex', gap: 14, alignItems: 'center', marginBottom: 12 }}>
            <span className="ico lg tone-accent"><Icon name="sparkle" size={26} /></span>
            <div><h2 style={{ margin: 0 }}>Тариф</h2><span className="muted">Старт · бесплатно на время пилота</span></div>
          </div>
          <p className="muted small">Push-уведомления на телефон, история 90 дней и второй родитель появятся в тарифе «Семья».</p>
          <Link href="/#price" className="btn soft">Сравнить тарифы</Link>
        </div>

        <div className="card">
          <div style={{ display: 'flex', gap: 14, alignItems: 'center', marginBottom: 12 }}>
            <span className="ico lg tone-ok"><Icon name="lock" size={26} /></span>
            <div><h2 style={{ margin: 0 }}>Ваши данные</h2><span className="muted">Что мы храним и как долго</span></div>
          </div>
          <ul className="checks">
            {[
              'Почту родителя: чтобы вы могли войти.',
              'Связь «родитель — телефон ребёнка» и статус телефона (включён ли режим, когда был на связи).',
              'События: тип, уверенность, время. Хранятся 30 дней, затем удаляются.',
              'Звук: никогда. Он не покидает телефон ребёнка.',
            ].map((t) => <li key={t}><Icon name="check" size={20} /><span>{t}</span></li>)}
          </ul>
          <p className="small" style={{ marginTop: 16 }}><Link href="/privacy/">Политика приватности</Link></p>
        </div>

        <div className="card" style={{ borderColor: 'color-mix(in srgb, var(--danger) 35%, var(--line))' }}>
          <h2 style={{ color: 'var(--danger)' }}>Удалить аккаунт</h2>
          <p className="muted">Удалятся аккаунт, все привязки, события и история сеансов. Это нельзя отменить.</p>
          <button className="danger" onClick={remove} disabled={busy}><Icon name="trash" size={18} />{busy ? 'Удаляем…' : 'Удалить аккаунт и данные'}</button>
          {err && <p className="err" role="alert" style={{ marginTop: 12 }}>{err}</p>}
        </div>
      </div>
    </Shell>
  );
}
