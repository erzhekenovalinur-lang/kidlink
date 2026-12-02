'use client';

import { useEffect, useMemo, useState } from 'react';
import EventItem from '@/components/EventItem';
import Icon from '@/components/Icon';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { EVENT_LOOK, EVENT_TITLES, REAL_EVENT_TYPES, eventTitle, type EventType } from '@/lib/eventTypes';
import { mapUrl, markSeen, watchEvents, watchLinks, type ChildLink, type EventRec } from '@/lib/repo';

function dayLabel(d: Date | null): string {
  if (!d) return 'Только что';
  const today = new Date(); today.setHours(0, 0, 0, 0);
  const that = new Date(d); that.setHours(0, 0, 0, 0);
  const diff = Math.round((today.getTime() - that.getTime()) / 86_400_000);
  if (diff === 0) return 'Сегодня';
  if (diff === 1) return 'Вчера';
  return d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'long', weekday: 'long' });
}

export default function Events() {
  const { user } = useAuth();
  const [events, setEvents] = useState<EventRec[] | null>(null);
  const [links, setLinks] = useState<ChildLink[]>([]);
  const [filter, setFilter] = useState<EventType | 'all'>('all');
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
          for (const e of added) {
            if (e.isTest) continue;
            if (e.type === 'help') {
              // Не исчезает сама: родитель должен увидеть.
              const n = new Notification('KidLink: ребёнок просит помощи', {
                body: e.loc
                  ? 'Нажата кнопка «Нужна помощь». Нажмите, чтобы открыть место на карте.'
                  : 'Нажата кнопка «Нужна помощь». Свяжитесь с ребёнком.',
                requireInteraction: true,
              });
              const loc = e.loc;
              if (loc) n.onclick = () => { window.open(mapUrl(loc), '_blank', 'noopener'); n.close(); };
            } else if (e.type === 'checkin') {
              new Notification('KidLink: всё хорошо', { body: 'Ребёнок отметился кнопкой «Всё хорошо».' });
            } else {
              new Notification(`KidLink: ${eventTitle(e.type)}`, { body: `Уверенность ${Math.round(e.confidence * 100)}%` });
            }
          }
        }
      },
      (e) => setErr(e.message.includes('index')
        ? 'Нужен индекс Firestore: выполните firebase deploy --only firestore:indexes и подождите пару минут.'
        : e.message),
    );
    // emailVerified: после «Я подтвердил(а)» объект user тот же, меняется только флаг.
  }, [user, user?.emailVerified]);

  useEffect(() => (user?.emailVerified ? watchLinks(user.uid, setLinks) : undefined), [user, user?.emailVerified]);

  const names = new Map(links.map((l) => [l.childUid, l.childName]));
  const many = links.length > 1;
  const list = (events ?? []).filter((e) => !(hideTests && e.isTest) && (filter === 'all' || e.type === filter));
  const unseen = list.filter((e) => !e.seen).map((e) => e.id);
  const present = useMemo(() => new Set((events ?? []).map((e) => e.type)), [events]);

  const groups: { label: string; items: EventRec[] }[] = [];
  for (const e of list) {
    const label = dayLabel(e.createdAt);
    const g = groups[groups.length - 1];
    if (g && g.label === label) g.items.push(e); else groups.push({ label, items: [e] });
  }

  return (
    <Shell title="События" subtitle="Что услышала нейросеть на телефоне ребёнка. Звука здесь нет: только тип и время."
      actions={<button className="ghost" disabled={!unseen.length} onClick={() => markSeen(unseen)}><Icon name="check" size={18} />Всё просмотрено</button>}>

      {notif === 'default' && (
        <div className="card tint" style={{ display: 'flex', gap: 14, alignItems: 'center', flexWrap: 'wrap', marginBottom: 20 }}>
          <Icon name="bell" size={24} style={{ color: 'var(--brand-strong)' }} />
          <span style={{ flex: 1, minWidth: 200 }}>Включите уведомления, чтобы узнавать о событиях, пока эта вкладка открыта.</span>
          <button onClick={async () => setNotif(await Notification.requestPermission())}>Включить</button>
        </div>
      )}
      {notif === 'granted' && <p className="muted small">Уведомления приходят, пока эта вкладка открыта. Push при закрытом сайте появится в тарифе «Семья».</p>}

      <div className="row" role="group" aria-label="Фильтр по типу">
        <button className="chip" aria-pressed={filter === 'all'} onClick={() => setFilter('all')}>Все</button>
        {REAL_EVENT_TYPES.filter((t) => present.has(t)).map((t) => (
          <button key={t} className="chip" aria-pressed={filter === t} onClick={() => setFilter(t)}>
            <Icon name={EVENT_LOOK[t].icon} size={16} />{EVENT_TITLES[t]}
          </button>
        ))}
        <label className="check" style={{ margin: '0 0 0 auto', alignItems: 'center' }}>
          <input type="checkbox" checked={hideTests} onChange={(e) => setHideTests(e.target.checked)} />
          <span className="small">Скрыть тестовые</span>
        </label>
      </div>

      {err && <p className="err" role="alert">{err}</p>}
      {events === null && !err ? <p className="muted">Загрузка…</p> : list.length === 0 ? (
        <div className="card empty">
          <div className="ico lg tone-ok"><Icon name="shield" size={28} /></div>
          <h2>Событий нет</h2>
          <p className="muted" style={{ maxWidth: 480, margin: '0 auto' }}>
            Это не гарантия безопасности: мониторинг может быть выключен, а модель может ошибиться.
            Проверьте статус телефона на главной.
          </p>
        </div>
      ) : (
        <div aria-live="polite">
          {groups.map((g) => (
            <section key={g.label}>
              <div className="day">{g.label}</div>
              <ul className="feed">
                {g.items.map((e) => <EventItem key={e.id} e={e} childName={many ? names.get(e.childUid) : undefined} onSeen={() => markSeen([e.id])} />)}
              </ul>
            </section>
          ))}
        </div>
      )}
    </Shell>
  );
}
