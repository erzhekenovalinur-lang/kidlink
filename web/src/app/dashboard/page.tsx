'use client';

import Link from 'next/link';
import { useEffect, useState } from 'react';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { watchDevice, watchLinks, unlinkChild, type ChildLink, type DeviceState } from '@/lib/repo';

function status(d: DeviceState | null): { text: string; ok: boolean } {
  // Телефон отмечается раз в минуту; запас на задержки сети.
  const fresh = !!d?.lastSeen && Date.now() - d.lastSeen.getTime() < 150_000;
  if (d && fresh && d.inSession) return { text: 'Идёт сеанс прослушивания', ok: true };
  if (d && fresh && d.monitoring) return { text: 'Мониторинг звуков включён', ok: true };
  if (d && fresh && d.ready) return { text: 'Готов к прослушиванию по запросу', ok: true };
  if (d?.lastSeen) return { text: `Ничего не включено (был на связи ${d.lastSeen.toLocaleString('ru-RU')})`, ok: false };
  return { text: 'Нет данных об устройстве', ok: false };
}

function ChildCard({ link, parentUid }: { link: ChildLink; parentUid: string }) {
  const [dev, setDev] = useState<DeviceState | null>(null);
  const [, force] = useState(0);
  useEffect(() => watchDevice(link.childUid, setDev), [link.childUid]);
  useEffect(() => { const t = setInterval(() => force((x) => x + 1), 30_000); return () => clearInterval(t); }, []);
  const s = status(dev);
  return (
    <div className="card">
      <h2 style={{ margin: 0 }}>{link.childName}</h2>
      <p style={{ color: s.ok ? 'var(--ok)' : 'var(--muted)' }}>{s.text}</p>
      <button className="ghost danger" onClick={async () => {
        if (!confirm(`Отвязать телефон «${link.childName}»? События этого телефона тоже будут удалены.`)) return;
        try { await unlinkChild(parentUid, link.childUid); }
        catch (e) { alert(`Не удалось отвязать: ${e instanceof Error ? e.message : String(e)}`); }
      }}>Отвязать</button>
    </div>
  );
}

export default function Dashboard() {
  const { user } = useAuth();
  const [links, setLinks] = useState<ChildLink[] | null>(null);
  // emailVerified в зависимостях: после «Я подтвердил(а)» объект user тот же, меняется только флаг.
  const verified = user?.emailVerified === true;
  useEffect(() => (user && verified ? watchLinks(user.uid, setLinks) : undefined), [user, verified]);

  return (
    <Shell title="Кабинет родителя">
      {links === null ? <p>Загрузка…</p> : links.length === 0 ? (
        <div className="card">
          <p>Пока нет привязанных телефонов.</p>
          <Link className="btn" href="/pair/">Привязать телефон ребёнка</Link>
        </div>
      ) : links.map((l) => <ChildCard key={l.childUid} link={l} parentUid={user!.uid} />)}
      <p className="muted">
        KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком и может ошибаться.
        Отсутствие событий не гарантирует безопасность.
      </p>
    </Shell>
  );
}
