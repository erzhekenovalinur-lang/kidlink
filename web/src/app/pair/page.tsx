'use client';

import { useEffect, useState, type FormEvent } from 'react';
import Shell from '@/components/Shell';
import { useAuth } from '@/lib/auth';
import { createPairing, watchPairing } from '@/lib/repo';

export default function Pair() {
  const { user } = useAuth();
  const [name, setName] = useState('');
  const [code, setCode] = useState<string | null>(null);
  const [claimed, setClaimed] = useState(false);
  const [err, setErr] = useState('');
  const [left, setLeft] = useState(0);

  useEffect(() => (code ? watchPairing(code, setClaimed) : undefined), [code]);
  useEffect(() => {
    if (!code || claimed) return;
    const end = Date.now() + 15 * 60_000;
    const t = setInterval(() => setLeft(Math.max(0, Math.round((end - Date.now()) / 1000))), 1000);
    return () => clearInterval(t);
  }, [code, claimed]);

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (!user) return;
    setErr(''); setClaimed(false);
    try { setCode(await createPairing(user.uid, name || 'Ребёнок')); setLeft(15 * 60); }
    catch { setErr('Не удалось создать код. Проверьте, что email подтверждён.'); }
  }

  return (
    <Shell title="Привязать телефон ребёнка">
      {!code || (left === 0 && !claimed) ? (
        <form onSubmit={submit}>
          <label htmlFor="n">Имя ребёнка (видно только вам)</label>
          <input id="n" maxLength={40} value={name} onChange={(e) => setName(e.target.value)} />
          {err && <p className="err" role="alert">{err}</p>}
          <div className="row"><button type="submit">Получить код</button></div>
        </form>
      ) : claimed ? (
        <div className="card" role="status"><b>Готово!</b> Телефон привязан. Теперь на нём можно включить мониторинг звуков.</div>
      ) : (
        <div className="card">
          <p>Введите этот код в приложении KidLink на телефоне ребёнка (режим «Телефон ребёнка»):</p>
          <p className="code" aria-label={`Код ${code.split('').join(' ')}`}>{code}</p>
          <p className="muted">Действует ещё {Math.floor(left / 60)}:{String(left % 60).padStart(2, '0')}. Код одноразовый.</p>
        </div>
      )}
    </Shell>
  );
}
