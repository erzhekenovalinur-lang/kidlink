'use client';

import { useEffect, useState } from 'react';
import Icon from '@/components/Icon';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { MOVE_MODES, SIDED, moveExercise } from '@/lib/kidmove';
import { watchLinks, watchWorkouts, type ChildLink, type WorkoutRec } from '@/lib/repo';

// «Зарядка»: итоги игры KidMove на телефоне ребёнка. Только числа: видео с камеры не хранится
// и не отправляется. То же в приложении: lib/screens/workouts_screen.dart.

const pad = (n: number) => String(n).padStart(2, '0');
const dur = (s: number) => `${Math.floor(s / 60)}:${pad(s % 60)}`;

function dayLabel(d: Date | null): string {
  if (!d) return 'Только что';
  const today = new Date(); today.setHours(0, 0, 0, 0);
  const x = new Date(d); x.setHours(0, 0, 0, 0);
  const diff = Math.round((today.getTime() - x.getTime()) / 86_400_000);
  if (diff === 0) return 'Сегодня';
  if (diff === 1) return 'Вчера';
  return d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'long', ...(d.getFullYear() !== today.getFullYear() ? { year: 'numeric' } : {}) });
}

function Item({ w, childName }: { w: WorkoutRec; childName?: string }) {
  const ex = moveExercise(w.exercise);
  const best = w.unit === 's' ? `удержание ${w.maxAmplitude.toFixed(1)} с` : `амплитуда ${Math.round(w.maxAmplitude)}°`;
  const stars = Math.max(0, Math.min(3, w.stars));
  return (
    <li>
      <span className="ico lg tone-accent" style={{ fontSize: 26 }} aria-hidden="true">{ex.emoji}</span>
      <div style={{ minWidth: 0 }}>
        <div className="t">{childName ? `${childName} · ` : ''}{ex.title}</div>
        <div className="meta">
          {w.hits} {ex.countLabel} · {dur(w.seconds)} · {best}{SIDED.has(w.exercise) && MOVE_MODES[w.mode] ? ` · сторона: ${MOVE_MODES[w.mode]}` : ''}
        </div>
        <div style={{ display: 'flex', gap: 8, alignItems: 'center', marginTop: 4, flexWrap: 'wrap' }}>
          <span aria-label={`звёзд: ${stars} из 3`} style={{ color: 'var(--warn)', fontSize: 16, letterSpacing: 1 }}>
            {'★'.repeat(stars)}{'☆'.repeat(3 - stars)}
          </span>
          {w.record && <span className="pill tone-ok" style={{ padding: '2px 10px', fontSize: 13 }}>Новый рекорд</span>}
        </div>
      </div>
      <div className="time">
        <b style={{ fontSize: 20, color: 'var(--fg)' }}>{w.score}</b><br />очков
        {w.createdAt && <><br />{w.createdAt.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' })}</>}
      </div>
    </li>
  );
}

export default function Workouts() {
  const { user } = useAuth();
  const [list, setList] = useState<WorkoutRec[] | null>(null);
  const [links, setLinks] = useState<ChildLink[]>([]);
  const [err, setErr] = useState('');
  const verified = user?.emailVerified === true;
  useEffect(() => (user && verified ? watchWorkouts(user.uid, setList, (e) => setErr(e.message)) : undefined), [user, verified]);
  useEffect(() => (user && verified ? watchLinks(user.uid, setLinks) : undefined), [user, verified]);

  const names = new Map(links.map((l) => [l.childUid, l.childName]));
  const many = links.length > 1;
  const weekAgo = Date.now() - 7 * 86_400_000;
  const week = (list ?? []).filter((w) => !w.createdAt || w.createdAt.getTime() >= weekAgo);
  const stats = [
    { num: week.length, lbl: 'тренировок за 7 дней', tone: 'accent' },
    { num: Math.round(week.reduce((a, w) => a + w.seconds, 0) / 60), lbl: 'минут движения за 7 дней', tone: 'brand' },
    { num: week.filter((w) => w.record).length, lbl: 'новых рекордов', tone: 'ok' },
  ];

  const groups: { day: string; items: WorkoutRec[] }[] = [];
  for (const w of list ?? []) {
    const d = dayLabel(w.createdAt);
    if (groups.at(-1)?.day !== d) groups.push({ day: d, items: [] });
    groups.at(-1)!.items.push(w);
  }

  return (
    <Shell title="Зарядка" subtitle="Итоги игры KidMove на телефоне ребёнка. Видео с камеры не записывается и не отправляется.">
      {err ? <p style={{ color: 'var(--danger)' }}>{err.includes('index')
        ? 'Нужен индекс Firestore: выполните firebase deploy --only firestore:indexes и подождите пару минут.' : err}</p>
        : list === null ? <p className="muted">Загрузка…</p> : list.length === 0 ? (
          <div className="card empty">
            <div className="ico lg tone-accent"><Icon name="run" size={28} /></div>
            <h2>Тренировок пока не было</h2>
            <p className="muted" style={{ maxWidth: 480, margin: '0 auto' }}>
              На телефоне ребёнка откройте KidLink → «Зарядка» и пройдите любое упражнение.
              Здесь появятся очки, повторы и время.
            </p>
          </div>
        ) : (
          <>
            <div className="stats" style={{ marginBottom: 24 }}>
              {stats.map((s) => (
                <div key={s.lbl} className="card stat">
                  <span className={`ico lg tone-${s.tone}`}><Icon name="run" size={26} /></span>
                  <div><div className="num">{s.num}</div><div className="lbl">{s.lbl}</div></div>
                </div>
              ))}
            </div>
            {groups.map((g) => (
              <section key={g.day} style={{ marginBottom: 20 }}>
                <h3 className="muted" style={{ margin: '0 0 10px', fontSize: 15 }}>{g.day}</h3>
                <ul className="feed">
                  {g.items.map((w) => <Item key={w.id} w={w} childName={many ? names.get(w.childUid) : undefined} />)}
                </ul>
              </section>
            ))}
          </>
        )}

      <div className="card tint" style={{ marginTop: 28, display: 'flex', gap: 14, alignItems: 'flex-start' }}>
        <Icon name="shield" size={24} style={{ color: 'var(--brand-strong)' }} />
        <p className="small" style={{ margin: 0 }}>
          Зарядка не заменяет занятия со специалистом. Углы камера измеряет приблизительно.
          Если ребёнку больно, остановите упражнение.
        </p>
      </div>
    </Shell>
  );
}
