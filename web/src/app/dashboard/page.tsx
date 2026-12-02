'use client';

import Link from 'next/link';
import { useEffect, useState } from 'react';
import EventItem from '@/components/EventItem';
import Icon from '@/components/Icon';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { SOUND_TYPES, eventTitle } from '@/lib/eventTypes';
import {
  locCaption, mapUrl, markSeen, unlinkChild, watchDevice, watchEvents, watchLinks,
  type ChildLink, type DeviceState, type EventRec,
} from '@/lib/repo';

type Status = { text: string; tone: 'ok' | 'brand' | 'muted' | 'warn'; live: boolean; hint: string };

function status(d: DeviceState | null): Status {
  // Телефон отмечается раз в минуту; запас на задержки сети.
  const fresh = !!d?.lastSeen && Date.now() - d.lastSeen.getTime() < 150_000;
  if (d && fresh && d.inSession) return { text: 'Идёт сеанс прослушивания', tone: 'warn', live: true, hint: 'Ребёнок принял запрос на живой звук.' };
  if (d && fresh && d.monitoring) return { text: 'Мониторинг включён', tone: 'ok', live: true, hint: d.monitoringSince
    ? `Работает с ${d.monitoringSince.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' })}, уже ${span(Date.now() - d.monitoringSince.getTime())}. ${monitorDetails(d)}`
    : 'Нейросеть слушает на телефоне. Вы получите событие, если услышит опасный звук.' };
  if (d && fresh && d.ready) return { text: 'Готов к живому звуку', tone: 'brand', live: false, hint: 'Мониторинг выключен, но можно отправить запрос на живой звук.' };
  if (d?.lastSeen) return { text: 'Ничего не включено', tone: 'muted', live: false, hint: `Был на связи ${d.lastSeen.toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' })}.` };
  return { text: 'Ещё не выходил на связь', tone: 'muted', live: false, hint: 'Откройте KidLink на телефоне ребёнка и включите мониторинг.' };
}

/** «2 ч 10 мин», «15 мин», «меньше минуты». */
function span(ms: number): string {
  const min = Math.floor(ms / 60_000);
  if (min < 1) return 'меньше минуты';
  const h = Math.floor(min / 60), m = min % 60;
  return h === 0 ? `${m} мин` : m === 0 ? `${h} ч` : `${h} ч ${m} мин`;
}

/** Настройки, которые ребёнок выбрал на своём телефоне (родитель только видит). */
function monitorDetails(d: DeviceState): string {
  const sens: Record<string, string> = { low: 'низкая', normal: 'обычная', high: 'высокая' };
  const parts: string[] = [];
  if (d.sensitivity && sens[d.sensitivity]) parts.push(`Чувствительность ${sens[d.sensitivity]}`);
  if (d.categories) {
    parts.push(`отслеживает: ${d.categories.length >= SOUND_TYPES.length ? 'все звуки'
      : d.categories.length === 0 ? 'ничего' : d.categories.map((c) => eventTitle(c).toLowerCase()).join(', ')}`);
  }
  const t = parts.join(' · ');
  return t ? `${t[0].toUpperCase()}${t.slice(1)}.` : '';
}

function greeting(): string {
  const h = new Date().getHours();
  return h < 5 ? 'Доброй ночи' : h < 12 ? 'Доброе утро' : h < 18 ? 'Добрый день' : 'Добрый вечер';
}

function BatteryPill({ level, charging }: { level: number; charging: boolean }) {
  const tone = charging ? 'ok' : level <= 15 ? 'danger' : level <= 30 ? 'warn' : 'muted';
  return (
    <span className={`pill tone-${tone}`} title="Заряд телефона на момент последней связи"
      aria-label={`Заряд телефона ${level}%${charging ? ', заряжается' : ''}`}>
      <Icon name={charging ? 'bolt' : 'battery'} size={16} />{level}%{charging ? ' · заряжается' : ''}
    </span>
  );
}

function HelpAlert({ events, names }: { events: EventRec[]; names: Map<string, string> }) {
  const e = events[0];
  // Место из самого свежего сигнала, где оно есть.
  const loc = events.find((x) => x.loc)?.loc ?? null;
  return (
    <div className="help-alert" role="alert">
      <span className="ico lg tone-danger"><Icon name="sos" size={30} /></span>
      {/* Основа 320px: если места мало, кнопки уходят на новую строку, а не сжимают текст. */}
      <div style={{ flex: '1 1 320px', minWidth: 0 }}>
        <h2>{names.get(e.childUid) ?? 'Ребёнок'}: «Нужна помощь»</h2>
        <p className="small" style={{ margin: '2px 0 6px', fontWeight: 700 }}>
          Нажато в {e.createdAt?.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' }) ?? '…'}
          {events.length > 1 && <> · сигналов: {events.length}</>}
        </p>
        <p style={{ margin: 0 }}>Ребёнок сам нажал кнопку. Свяжитесь с ним. Если есть опасность, звоните 112.</p>
        {loc ? (
          <p className="small" style={{ margin: '8px 0 0', fontWeight: 700, display: 'flex', gap: 6, alignItems: 'center' }}>
            <Icon name="pin" size={18} style={{ color: 'var(--danger)', flex: 'none' }} />
            <span>Где был телефон{locCaption(loc) && <>: {locCaption(loc)}</>}</span>
          </p>
        ) : (
          <p className="small muted" style={{ margin: '8px 0 0' }}>
            Место не пришло: геолокация на телефоне ребёнка выключена или не разрешена.
          </p>
        )}
      </div>
      <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
        {loc && (
          <a className="btn ghost danger" href={mapUrl(loc)} target="_blank" rel="noopener noreferrer">
            <Icon name="pin" size={18} />Открыть на карте
          </a>
        )}
        <button className="danger" onClick={() => markSeen(events.map((x) => x.id))}><Icon name="check" size={18} />Увидено</button>
      </div>
    </div>
  );
}

function ChildCard({ link, parentUid, last }: { link: ChildLink; parentUid: string; last?: EventRec }) {
  const [dev, setDev] = useState<DeviceState | null>(null);
  const [, force] = useState(0);
  useEffect(() => watchDevice(link.childUid, setDev), [link.childUid]);
  useEffect(() => { const t = setInterval(() => force((x) => x + 1), 30_000); return () => clearInterval(t); }, []);
  const s = status(dev);
  return (
    <div className="card">
      <div className="card-head">
        <div style={{ display: 'flex', gap: 14, alignItems: 'center', minWidth: 0 }}>
          <span className="ico lg tone-accent" style={{ fontSize: 22, fontWeight: 800 }}>{link.childName.slice(0, 1).toUpperCase()}</span>
          <div style={{ minWidth: 0 }}>
            <h2 style={{ margin: 0, overflow: 'hidden', textOverflow: 'ellipsis' }}>{link.childName}</h2>
            <span className="muted small">Телефон ребёнка</span>
          </div>
        </div>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', justifyContent: 'flex-end' }}>
          <span className={`pill tone-${s.tone}`}><span className={`dot${s.live ? ' live' : ''}`} />{s.text}</span>
          {dev?.battery != null && <BatteryPill level={dev.battery} charging={dev.charging} />}
        </div>
      </div>
      <p className="muted small">{s.hint}</p>
      <div className="card flat" style={{ background: 'var(--surface-2)', border: 0, padding: '12px 14px', display: 'flex', gap: 10, alignItems: 'center' }}>
        <Icon name="clock" size={18} className="muted" />
        <span className="small">
          {last ? <>Последнее событие: <b>{last.isTest ? 'тестовое' : eventTitle(last.type).toLowerCase()}</b>, {last.createdAt?.toLocaleString('ru-RU', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }) ?? '…'}</>
            : 'Событий пока не было.'}
        </span>
      </div>
      <div className="row" style={{ marginBottom: 0 }}>
        <Link className="btn soft" href="/events/"><Icon name="bell" size={18} />События</Link>
        <Link className="btn quiet" href="/report/"><Icon name="chart" size={18} />Неделя</Link>
        <Link className="btn quiet" href="/workouts/"><Icon name="run" size={18} />Зарядка</Link>
        <button className="quiet" onClick={async () => {
          if (!confirm(`Отвязать телефон «${link.childName}»? События и итоги зарядки этого телефона тоже будут удалены.`)) return;
          try { await unlinkChild(parentUid, link.childUid); }
          catch (e) { alert(`Не удалось отвязать: ${e instanceof Error ? e.message : String(e)}`); }
        }}><Icon name="trash" size={18} />Отвязать</button>
      </div>
    </div>
  );
}

export default function Dashboard() {
  const { user } = useAuth();
  const [links, setLinks] = useState<ChildLink[] | null>(null);
  const [events, setEvents] = useState<EventRec[]>([]);
  // emailVerified в зависимостях: после «Я подтвердил(а)» объект user тот же, меняется только флаг.
  const verified = user?.emailVerified === true;
  useEffect(() => (user && verified ? watchLinks(user.uid, setLinks) : undefined), [user, verified]);
  useEffect(() => (user && verified ? watchEvents(user.uid, (all) => setEvents(all), () => undefined) : undefined), [user, verified]);

  const real = events.filter((e) => !e.isTest);
  const unseen = real.filter((e) => !e.seen).length;
  const day = real.filter((e) => e.createdAt && Date.now() - e.createdAt.getTime() < 86_400_000).length;
  const names = new Map((links ?? []).map((l) => [l.childUid, l.childName]));
  const many = (links?.length ?? 0) > 1;

  return (
    <Shell title={`${greeting()}!`} subtitle="Здесь видно, включён ли мониторинг и что услышала нейросеть."
      actions={<Link className="btn" href="/pair/"><Icon name="link" size={18} />Привязать телефон</Link>}>

      {(() => {
        const help = events.filter((e) => e.type === 'help' && !e.seen);
        return help.length > 0 ? <HelpAlert events={help} names={names} /> : null;
      })()}

      <div className="stats" style={{ marginBottom: 24 }}>
        {[
          { icon: 'phone' as const, tone: 'brand', num: links?.length ?? '…', lbl: 'привязано телефонов' },
          { icon: 'bell' as const, tone: unseen ? 'accent' : 'ok', num: unseen, lbl: unseen ? 'новых событий' : 'новых событий нет' },
          { icon: 'clock' as const, tone: 'muted', num: day, lbl: 'событий за сутки' },
        ].map((s) => (
          <div key={s.lbl} className="card stat">
            <span className={`ico lg tone-${s.tone}`}><Icon name={s.icon} size={26} /></span>
            <div><div className="num">{s.num}</div><div className="lbl">{s.lbl}</div></div>
          </div>
        ))}
      </div>

      {links === null ? <p className="muted">Загрузка…</p> : links.length === 0 ? (
        <div className="card empty">
          <div className="ico lg tone-brand"><Icon name="phone" size={28} /></div>
          <h2>Привяжите телефон ребёнка</h2>
          <p className="muted" style={{ maxWidth: 460, margin: '0 auto 20px' }}>Это займёт пару минут. Вы получите одноразовый код и введёте его в приложении KidLink на телефоне ребёнка.</p>
          <Link className="btn lg" href="/pair/">Начать<Icon name="arrowRight" size={20} /></Link>
        </div>
      ) : (
        <div className="grid-2">
          {links.map((l) => <ChildCard key={l.childUid} link={l} parentUid={user!.uid} last={events.find((e) => e.childUid === l.childUid)} />)}
        </div>
      )}

      {events.length > 0 && (
        <>
          <div className="card-head" style={{ marginTop: 36 }}>
            <h2 style={{ margin: 0 }}>Последние события</h2>
            <Link href="/events/" className="btn quiet">Все события<Icon name="arrowRight" size={18} /></Link>
          </div>
          <ul className="feed" aria-live="polite">
            {events.slice(0, 5).map((e) => <EventItem key={e.id} e={e} childName={many ? names.get(e.childUid) : undefined} onSeen={() => markSeen([e.id])} />)}
          </ul>
        </>
      )}

      <div className="card tint" style={{ marginTop: 36, display: 'flex', gap: 14, alignItems: 'flex-start' }}>
        <Icon name="shield" size={24} style={{ color: 'var(--brand-strong)' }} />
        <p className="small" style={{ margin: 0 }}>
          KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком и может ошибаться.
          Отсутствие событий не гарантирует безопасность.
        </p>
      </div>
    </Shell>
  );
}
