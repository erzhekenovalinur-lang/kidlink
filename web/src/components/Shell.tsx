'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useEffect, useState, type ReactNode } from 'react';
import { reload, sendEmailVerification, signOut } from 'firebase/auth';
import { auth } from '@/lib/firebase';
import { useAuth } from '@/lib/auth';
import { watchEvents } from '@/lib/repo';
import Brand from './Brand';
import Icon, { type IconName } from './Icon';

const NAV: { href: string; label: string; icon: IconName }[] = [
  { href: '/dashboard/', label: 'Главная', icon: 'home' },
  { href: '/events/', label: 'События', icon: 'bell' },
  { href: '/report/', label: 'Неделя', icon: 'chart' },
  { href: '/workouts/', label: 'Зарядка', icon: 'run' },
  { href: '/pair/', label: 'Привязать', icon: 'link' },
  { href: '/settings/', label: 'Настройки', icon: 'settings' },
];

/** Каркас кабинета для вошедшего родителя с подтверждённой почтой. */
export default function Shell({ title, subtitle, actions, children }: {
  title: string; subtitle?: ReactNode; actions?: ReactNode; children: ReactNode;
}) {
  const { user, loading, refresh } = useAuth();
  const router = useRouter();
  const path = usePathname();
  const [msg, setMsg] = useState('');
  const [unseen, setUnseen] = useState(0);
  const verified = user?.emailVerified === true;

  useEffect(() => {
    if (!loading && !user) router.replace('/login/');
  }, [loading, user, router]);

  useEffect(() => (user && verified
    ? watchEvents(user.uid, (all) => setUnseen(all.filter((e) => !e.seen && !e.isTest).length), () => undefined)
    : undefined), [user, verified]);

  if (loading || !user) {
    return <main className="wrap narrow" style={{ paddingTop: 96 }}><p className="muted center">Загрузка…</p></main>;
  }

  if (!verified) {
    return (
      <main className="wrap narrow" style={{ paddingTop: 64, paddingBottom: 64 }}>
        <Brand />
        <div className="card" style={{ marginTop: 24 }}>
          <div className="ico lg tone-accent" style={{ marginBottom: 16 }}><Icon name="bell" size={28} /></div>
          <h1>Подтвердите почту</h1>
          <p>Мы отправили письмо на <b>{user.email}</b>. Откройте ссылку из письма и вернитесь сюда.</p>
          <p className="muted small">Пока адрес не подтверждён, привязать телефон ребёнка нельзя: так мы защищаем детей от чужих аккаунтов.</p>
          <div className="row">
            <button onClick={async () => {
              await reload(user); await user.getIdToken(true); refresh();
              setMsg(user.emailVerified ? '' : 'Почта пока не подтверждена. Проверьте папку «Спам».');
            }}><Icon name="check" />Я подтвердил(а)</button>
            <button className="ghost" onClick={async () => {
              try { await sendEmailVerification(user); setMsg('Письмо отправлено ещё раз.'); }
              catch { setMsg('Слишком частые запросы, подождите минуту.'); }
            }}>Отправить ещё раз</button>
          </div>
          {msg && <p role="status" className="muted">{msg}</p>}
          <button className="quiet" onClick={() => signOut(auth)}><Icon name="logout" size={18} />Выйти</button>
        </div>
      </main>
    );
  }

  const count = (href: string) => (href === '/events/' && unseen > 0
    ? <span className="count" aria-label={`${unseen} новых`}>{unseen > 99 ? '99+' : unseen}</span> : null);

  return (
    <div className="app">
      <aside className="side" aria-label="Меню кабинета">
        <Brand href="/dashboard/" />
        {NAV.map((n) => (
          <Link key={n.href} href={n.href} className="nav" aria-current={path === n.href ? 'page' : undefined}>
            <Icon name={n.icon} />{n.label}{count(n.href)}
          </Link>
        ))}
        <div className="me">
          <span className="muted">Вы вошли как</span>
          <b title={user.email ?? ''}>{user.email}</b>
          <button className="quiet" style={{ marginTop: 6, paddingLeft: 0 }} onClick={() => signOut(auth).then(() => router.replace('/'))}>
            <Icon name="logout" size={18} />Выйти
          </button>
        </div>
      </aside>

      <main className="main">
        <div className="mobile-head"><Brand href="/dashboard/" /></div>
        <div className="page-head">
          <div>
            <h1>{title}</h1>
            {subtitle && <p className="muted">{subtitle}</p>}
          </div>
          {actions && <div className="row" style={{ margin: 0 }}>{actions}</div>}
        </div>
        {children}
      </main>

      <nav className="tabbar" aria-label="Меню кабинета (мобильное)">
        {NAV.map((n) => (
          <Link key={n.href} href={n.href} aria-current={path === n.href ? 'page' : undefined}>
            <Icon name={n.icon} />{n.label}{count(n.href)}
          </Link>
        ))}
      </nav>
    </div>
  );
}
