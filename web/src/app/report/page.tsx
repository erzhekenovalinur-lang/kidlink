'use client';

import { useEffect, useState } from 'react';
import Icon, { type IconName } from '@/components/Icon';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { eventLook, eventTitle, isSignal } from '@/lib/eventTypes';
import { getEventsSince, getSessionsSince, type EventRec, type SessionRec } from '@/lib/repo';

// Отчёт «Как прошла неделя». Только из уже хранимых данных (события живут 30 дней,
// сеансы: время и результат). Ничего нового не собирается. То же в приложении: weekly_report_screen.dart.

const DAYS = 7;
const WD = ['вс', 'пн', 'вт', 'ср', 'чт', 'пт', 'сб'];
const sameDay = (a: Date, b: Date) => a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();

function plural(n: number, one: string, few: string, many: string) {
  const m10 = n % 10, m100 = n % 100;
  if (m10 === 1 && m100 !== 11) return `${n} ${one}`;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return `${n} ${few}`;
  return `${n} ${many}`;
}
const evWord = (n: number) => plural(n, 'событие', 'события', 'событий');

function headline(sounds: number, helps: number) {
  if (helps > 0) return `Ребёнок просил помощи: ${plural(helps, 'раз', 'раза', 'раз')}. Обсудите, что случилось.`;
  if (sounds === 0) return 'За неделю нейросеть не услышала опасных звуков.';
  if (sounds <= 3) return `Спокойная неделя: всего ${evWord(sounds)}.`;
  return `За неделю ${evWord(sounds)}. Посмотрите, в какие дни их было больше.`;
}

function timeOfDay(list: EventRec[]) {
  const names = ['ночью (0–6)', 'утром (6–12)', 'днём (12–18)', 'вечером (18–24)'];
  const c = [0, 0, 0, 0];
  for (const e of list) c[Math.floor(e.createdAt!.getHours() / 6)]++;
  const best = c.indexOf(Math.max(...c));
  return `Чаще всего ${names[best]}: ${evWord(c[best])}.`;
}

export default function Report() {
  const { user } = useAuth();
  const [data, setData] = useState<{ events: EventRec[]; sessions: SessionRec[] } | null>(null);
  const [err, setErr] = useState('');
  const verified = user?.emailVerified === true;

  useEffect(() => {
    if (!user || !verified) return;
    Promise.all([getEventsSince(user.uid, DAYS), getSessionsSince(user.uid, DAYS)])
      .then(([events, sessions]) => setData({ events, sessions }))
      .catch((e: Error) => setErr(e.message));
  }, [user, verified]);

  const today = new Date(); today.setHours(0, 0, 0, 0);
  const days = Array.from({ length: DAYS }, (_, i) => new Date(today.getTime() - (DAYS - 1 - i) * 86_400_000));
  const fmt = (d: Date) => d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'long' });

  const real = (data?.events ?? []).filter((e) => !e.isTest && e.createdAt);
  const sounds = real.filter((e) => !isSignal(e.type));
  const checkins = real.filter((e) => e.type === 'checkin').length;
  const helps = real.filter((e) => e.type === 'help').length;
  const listened = (data?.sessions ?? []).filter((s) => s.acceptedAt).length;
  const perDay = days.map((d) => sounds.filter((e) => sameDay(e.createdAt!, d)).length);
  const max = Math.max(0, ...perDay);
  const byType = new Map<string, number>();
  for (const e of sounds) byType.set(e.type, (byType.get(e.type) ?? 0) + 1);
  const types = [...byType.entries()].sort((a, b) => b[1] - a[1]);

  const stats: { icon: IconName; tone: string; num: number; lbl: string }[] = [
    { icon: 'wave', tone: 'brand', num: sounds.length, lbl: 'опасных звуков' },
    { icon: 'heart', tone: 'ok', num: checkins, lbl: '«Всё хорошо»' },
    { icon: 'sos', tone: helps ? 'danger' : 'muted', num: helps, lbl: '«Нужна помощь»' },
    { icon: 'mic', tone: 'accent', num: listened, lbl: 'сеансов «Слушать»' },
  ];

  return (
    <Shell title="Как прошла неделя" subtitle={`${fmt(days[0])} – ${fmt(days[DAYS - 1])}`}>
      {err ? <p style={{ color: 'var(--danger)' }}>{err.includes('index')
        ? 'Нужен индекс Firestore: выполните firebase deploy --only firestore:indexes и подождите пару минут.' : err}</p>
        : !data ? <p className="muted">Загрузка…</p> : (
        <>
          <h2 style={{ marginTop: 0 }}>{headline(sounds.length, helps)}</h2>

          <div className="stats four" style={{ margin: '20px 0 24px' }}>
            {stats.map((s) => (
              <div key={s.lbl} className="card stat">
                <span className={`ico lg tone-${s.tone}`}><Icon name={s.icon} size={26} /></span>
                <div><div className="num">{s.num}</div><div className="lbl">{s.lbl}</div></div>
              </div>
            ))}
          </div>

          <div className="grid-2">
            <div className="card">
              <h2 style={{ marginTop: 0 }}>Опасные звуки по дням</h2>
              <div className="bars" role="img"
                aria-label={`Опасные звуки по дням: ${days.map((d, i) => `${WD[d.getDay()]} ${perDay[i]}`).join(', ')}`}>
                {days.map((d, i) => (
                  <div key={i} className="col" tabIndex={0}>
                    <span className="tip">{fmt(d)}: {perDay[i]}</span>
                    {max > 0 && perDay[i] === max && <span className="val">{perDay[i]}</span>}
                    <div className={`bar${perDay[i] ? '' : ' zero'}`}
                      style={perDay[i] ? { height: `${Math.max(4, (perDay[i] / max) * 100)}%` } : undefined} />
                  </div>
                ))}
              </div>
              <div className="bar-labels" aria-hidden="true">
                {days.map((d, i) => <span key={i} className={i === DAYS - 1 ? 'today' : ''}>{i === DAYS - 1 ? 'сег.' : WD[d.getDay()]}</span>)}
              </div>
              {sounds.length > 0 && <p className="muted small" style={{ marginBottom: 0 }}>{timeOfDay(sounds)}</p>}
            </div>

            <div className="card">
              <h2 style={{ marginTop: 0 }}>Что слышала нейросеть</h2>
              {types.length === 0 ? <p className="muted">За неделю опасных звуков не было.</p> : types.map(([t, n]) => {
                const look = eventLook(t);
                return (
                  <div key={t} className="type-row">
                    <span className={`ico tone-${look.tone}`}><Icon name={look.icon} /></span>
                    <div>
                      <b>{eventTitle(t)}</b>
                      <div className="track"><i style={{ width: `${(n / types[0][1]) * 100}%` }} /></div>
                    </div>
                    <b>{n}</b>
                  </div>
                );
              })}
            </div>
          </div>

          <div className="card tint" style={{ marginTop: 24, display: 'flex', gap: 14, alignItems: 'flex-start' }}>
            <Icon name="shield" size={24} style={{ color: 'var(--brand-strong)' }} />
            <p className="small" style={{ margin: 0 }}>
              Отчёт собран из событий, которые и так хранятся 30 дней. Пока мониторинг выключен, события не появляются,
              поэтому «ноль» не значит, что всё было спокойно. Тестовые события не учитываются.
            </p>
          </div>
        </>
      )}
    </Shell>
  );
}
