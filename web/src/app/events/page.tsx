'use client';

import { useEffect, useState } from 'react';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { eventTitle } from '@/lib/eventTypes';
import { markSeen, watchEvents, type EventRec } from '@/lib/repo';

export default function Events() {
  const { user } = useAuth();
  const [events, setEvents] = useState<EventRec[] | null>(null);
  const [hideTests, setHideTests] = useState(false);
  const [err, setErr] = useState('');
  const [notif, setNotif] = useState<NotificationPermission | 'unsupported'>('default');

  useEffect(() => {
    setNotif(typeof Notification === 'undefined' ? 'unsupported' : Notification.permission);
  }, []);

  useEffect(() => {
    if (!user?.emailVerified) return;
    return watchEvents(
      user.uid,
      (all, added) => {
        setEvents(all);
        // Браузерное уведомление только о настоящих событиях и только пока вкладка открыта.
        if (typeof Notification !== 'undefined' && Notification.permission === 'granted') {
          for (const e of added) if (!e.isTest) new Notification(`KidLink: ${eventTitle(e.type)}`, { body: `Уверенность ${Math.round(e.confidence * 100)}%` });
        }
      },
      (e) => setErr(e.message.includes('index')
        ? 'Нужен индекс Firestore: выполните firebase deploy --only firestore:indexes и подождите пару минут.'
        : e.message),
    );
    // emailVerified: после «Я подтвердил(а)» объект user тот же, меняется только флаг.
  }, [user, user?.emailVerified]);

  const list = (events ?? []).filter((e) => !(hideTests && e.isTest));
  const unseen = list.filter((e) => !e.seen).map((e) => e.id);

  return (
    <Shell title="События">
      <div className="row">
        <button className="ghost" disabled={!unseen.length} onClick={() => markSeen(unseen)}>Отметить всё просмотренным</button>
        <label style={{ margin: 0, fontWeight: 400 }}>
          <input type="checkbox" style={{ width: 'auto', minHeight: 0, marginRight: 8 }} checked={hideTests} onChange={(e) => setHideTests(e.target.checked)} />
          Скрыть тестовые
        </label>
        {notif === 'default' && <button className="ghost" onClick={async () => setNotif(await Notification.requestPermission())}>Включить уведомления в браузере</button>}
      </div>
      {notif === 'granted' && <p className="muted">Уведомления приходят, пока эта вкладка открыта. Для работы при закрытом сайте нужен push (см. README, этап «Push»).</p>}
      {err && <p className="err" role="alert">{err}</p>}
      {events === null && !err ? <p>Загрузка…</p> : list.length === 0 ? (
        <p>Событий пока нет. Это не гарантия безопасности: мониторинг может быть выключен, а модель может ошибиться.</p>
      ) : (
        <ul className="events" aria-live="polite">
          {list.map((e) => (
            <li key={e.id} className={e.seen ? '' : 'unseen'} onClick={() => !e.seen && markSeen([e.id])}>
              {e.isTest && <span className="badge test">ТЕСТ</span>} {eventTitle(e.type)}
              <div className="muted">
                {e.createdAt?.toLocaleString('ru-RU') ?? '…'}
                {!e.isTest && ` · уверенность ${Math.round(e.confidence * 100)}%${e.label ? ` · класс модели: ${e.label}` : ''}`}
              </div>
            </li>
          ))}
        </ul>
      )}
    </Shell>
  );
}
