'use client';

import Link from 'next/link';
import { useEffect, useState, type CSSProperties, type FormEvent } from 'react';
import Icon from '@/components/Icon';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { createPairing, watchPairing } from '@/lib/repo';

const TTL = 15 * 60;

export default function Pair() {
  const { user } = useAuth();
  const [name, setName] = useState('');
  const [code, setCode] = useState<string | null>(null);
  const [claimed, setClaimed] = useState(false);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const [left, setLeft] = useState(0);

  useEffect(() => (code ? watchPairing(code, setClaimed) : undefined), [code]);
  useEffect(() => {
    if (!code || claimed) return;
    const end = Date.now() + TTL * 1000;
    const t = setInterval(() => setLeft(Math.max(0, Math.round((end - Date.now()) / 1000))), 1000);
    return () => clearInterval(t);
  }, [code, claimed]);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!user) return;
    setErr(''); setClaimed(false); setBusy(true);
    try { setCode(await createPairing(user.uid, name.trim() || 'Ребёнок')); setLeft(TTL); }
    catch { setErr('Не удалось создать код. Проверьте, что почта подтверждена, и попробуйте ещё раз.'); }
    finally { setBusy(false); }
  }

  const expired = !!code && left === 0 && !claimed;

  return (
    <Shell title="Привязать телефон" subtitle="Один код, и телефон ребёнка появится в кабинете.">
      <div className="grid-2" style={{ alignItems: 'start' }}>
        <div className="card">
          {claimed ? (
            <div className="empty" role="status" style={{ padding: '20px 0' }}>
              <div className="ico lg tone-ok"><Icon name="check" size={30} /></div>
              <h2>Телефон привязан!</h2>
              <p className="muted">Теперь на телефоне ребёнка можно включить мониторинг звуков. Статус появится на главной.</p>
              <div className="row" style={{ justifyContent: 'center' }}>
                <Link className="btn" href="/dashboard/">На главную</Link>
                <button className="ghost" onClick={() => { setCode(null); setClaimed(false); setName(''); }}>Привязать ещё</button>
              </div>
            </div>
          ) : !code || expired ? (
            <form onSubmit={submit}>
              <div className="ico lg tone-brand" style={{ marginBottom: 16 }}><Icon name="link" size={28} /></div>
              <h2>{expired ? 'Код истёк' : 'Как зовут ребёнка?'}</h2>
              <p className="muted">{expired ? 'Создайте новый: код действует 15 минут.' : 'Имя видно только вам, в кабинете. На сервер звук и личные данные ребёнка не передаются.'}</p>
              <label htmlFor="n">Имя или прозвище</label>
              <input id="n" maxLength={40} value={name} onChange={(e) => setName(e.target.value)} placeholder="Например, Алия" />
              {err && <p className="err" role="alert" style={{ marginTop: 12 }}>{err}</p>}
              <button type="submit" className="lg" disabled={busy} style={{ width: '100%', marginTop: 20 }}>
                {busy ? 'Создаём…' : 'Получить код'}
              </button>
            </form>
          ) : (
            <div className="center">
              <h2>Введите код на телефоне ребёнка</h2>
              <div className="code" aria-label={`Код ${code.split('').join(' ')}`}>
                {code.split('').map((c, i) => <span key={i}>{c}</span>)}
              </div>
              <div className="ring" style={{ '--p': (left / TTL) * 100 } as CSSProperties} role="timer" aria-label="Осталось времени">
                <span>{Math.floor(left / 60)}:{String(left % 60).padStart(2, '0')}</span>
              </div>
              <p className="muted small" style={{ marginTop: 12 }}>Код одноразовый. Ждём, пока телефон ребёнка его введёт…</p>
            </div>
          )}
        </div>

        <div className="card flat" style={{ background: 'transparent' }}>
          <h3>Что делать на телефоне ребёнка</h3>
          <ol className="steps">
            <li><span>Установите приложение <b>KidLink</b> на Android-телефон ребёнка.</span></li>
            <li><span>Откройте его и выберите <b>«Это телефон ребёнка»</b>.</span></li>
            <li><span>Введите код с этой страницы и нажмите <b>«Привязать»</b>.</span></li>
            <li><span>Вместе с ребёнком нажмите <b>«Включить мониторинг»</b> и разрешите микрофон и уведомления.</span></li>
          </ol>
          <div className="card tint" style={{ marginTop: 20, display: 'flex', gap: 12 }}>
            <Icon name="eye" size={22} style={{ color: 'var(--brand-strong)' }} />
            <p className="small" style={{ margin: 0 }}>Расскажите ребёнку, что делает KidLink и как его выключить. Доверие важнее любой технологии.</p>
          </div>
        </div>
      </div>
    </Shell>
  );
}
