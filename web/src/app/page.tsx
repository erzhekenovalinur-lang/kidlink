'use client';

import Link from 'next/link';
import Brand from '@/components/Brand';
import Icon, { type IconName } from '@/components/Icon';
import { useAuth } from '@/lib/auth';
import { EVENT_LOOK, EVENT_TITLES, REAL_EVENT_TYPES } from '@/lib/eventTypes';

const STEPS: { icon: IconName; title: string; text: string }[] = [
  { icon: 'mic', title: 'Ребёнок включает мониторинг', text: 'Одной кнопкой на своём телефоне. Пока он работает, на экране и в шторке видно «Микрофон ВКЛЮЧЁН». Выключить можно в любой момент.' },
  { icon: 'sparkle', title: 'Нейросеть слушает на телефоне', text: 'Модель различает 521 вид звуков и раз в секунду проверяет, нет ли среди них опасных. Без интернета, без записи, звук живёт в памяти около секунды.' },
  { icon: 'bell', title: 'Родитель получает событие', text: '«Звук разбитого стекла, 16:42, уверенность 87%». Только факт и время. Звука в событии нет и быть не может.' },
];

const AUDIENCE: { icon: IconName; title: string; text: string; soon?: boolean }[] = [
  { icon: 'user', title: 'Родители школьников', text: 'Первый телефон, дорога из школы, секции, дома с няней. Спокойствие без звонков каждые полчаса.' },
  { icon: 'heart', title: 'Семьи особых детей', text: 'Ребёнок может не позвонить и не рассказать, что случилось. KidLink заметит крик или плач за него.' },
  { icon: 'school', title: 'Школы и инклюзивные центры', text: 'Кнопка тревоги, которая срабатывает сама. Панель для персонала: на этапе пилота.', soon: true },
  { icon: 'users', title: 'Пожилые родственники', text: 'Тот же принцип: заметить крик о помощи или падение. В планах развития.', soon: true },
];

const FAQ: { q: string; a: string }[] = [
  { q: 'Это прослушка?', a: 'Нет. Звук анализируется на телефоне ребёнка и сразу стирается. На сервер уходит только название события и время. Живое прослушивание возможно только если ребёнок сам примет запрос, и во время сеанса это видно на экране.' },
  { q: 'Ребёнок знает, что мониторинг включён?', a: 'Всегда. Включить его можно только на телефоне ребёнка, пока он работает, висит постоянное уведомление «Микрофон ВКЛЮЧЁН» с кнопкой «Выключить». Скрытого режима нет и не будет.' },
  { q: 'Насколько точно распознавание?', a: 'Нейросеть ошибается: бывают ложные срабатывания и пропуски. Чтобы реже беспокоить зря, событие отправляется только если звук подтвердился несколько раз подряд. KidLink помогает заметить опасность, но не заменяет присмотр.' },
  { q: 'Нужен ли интернет?', a: 'Распознавание работает без интернета. Чтобы событие дошло до родителя, телефону нужна связь: мобильный интернет или Wi-Fi.' },
  { q: 'Какие телефоны поддерживаются?', a: 'Телефон ребёнка: Android 6 и новее. Кабинет родителя открывается в любом браузере, на компьютере или телефоне.' },
  { q: 'Как удалить данные?', a: 'В настройках кабинета одна кнопка удаляет аккаунт, привязки и все события. События и так хранятся не дольше 30 дней.' },
];

function PhoneMock() {
  return (
    <div style={{ position: 'relative', maxWidth: 360, margin: '0 auto' }} aria-hidden="true">
      <div className="phone">
        <div className="notch" />
        <div className="screen">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <b>Телефон ребёнка</b><Icon name="settings" size={18} />
          </div>
          <div className="mini live">
            <div style={{ display: 'flex', gap: 12, alignItems: 'center' }}>
              <span className="ico tone-danger"><Icon name="mic" /></span>
              <div style={{ flex: 1 }}>
                <div className="ttl">Микрофон ВКЛЮЧЁН</div>
                <div className="muted">Звуки анализируются на телефоне</div>
              </div>
            </div>
            <div className="bars" style={{ marginTop: 12 }}>{Array.from({ length: 22 }, (_, i) => <i key={i} />)}</div>
          </div>
          <div className="mini">
            <div className="muted small" style={{ marginBottom: 6 }}>Что слышит модель</div>
            {[['Речь', 62], ['Тишина', 30], ['Музыка', 8]].map(([l, v]) => (
              <div key={l} style={{ display: 'flex', alignItems: 'center', gap: 8, margin: '4px 0' }}>
                <span style={{ width: 58 }}>{l}</span>
                <span className="conf tone-brand" style={{ flex: 1, marginTop: 0 }}><i style={{ width: `${v}%` }} /></span>
                <span className="muted small">{v}%</span>
              </div>
            ))}
          </div>
          <div className="btn danger" style={{ marginTop: 'auto' }}>Выключить мониторинг</div>
        </div>
      </div>
      <div className="toast">
        <span className="ico tone-danger"><Icon name="glass" /></span>
        <div>
          <div style={{ fontWeight: 800 }}>Звук разбитого стекла</div>
          <div className="muted small">16:42 · уверенность 87%</div>
        </div>
      </div>
    </div>
  );
}

export default function Landing() {
  const { user } = useAuth();
  const signedIn = !!user && !user.isAnonymous;

  return (
    <>
      <header className="topbar">
        <div className="wrap">
          <Brand />
          <nav aria-label="Разделы">
            <a className="navlink" href="#how">Как работает</a>
            <a className="navlink" href="#privacy">Приватность</a>
            <a className="navlink" href="#who">Для кого</a>
            <a className="navlink" href="#price">Тарифы</a>
            <a className="navlink" href="#faq">Вопросы</a>
            {signedIn
              ? <Link className="btn" href="/dashboard/">Кабинет<Icon name="arrowRight" size={18} /></Link>
              : <Link className="btn ghost" href="/login/">Войти</Link>}
          </nav>
        </div>
      </header>

      <main>
        <section className="wrap hero">
          <div>
            <span className="eyebrow"><Icon name="sparkle" size={16} />Нейросеть на телефоне ребёнка</span>
            <h1>Слышит опасность.<br /><em>Не подслушивает.</em></h1>
            <p className="lead">
              KidLink сам распознаёт крик, плач, звон стекла или сирену рядом с ребёнком и сразу сообщает родителю.
              Звук не записывается и не покидает телефон.
            </p>
            <div className="row" style={{ marginTop: 28 }}>
              <Link className="btn lg" href={signedIn ? '/dashboard/' : '/login/?mode=up'}>
                {signedIn ? 'Открыть кабинет' : 'Начать бесплатно'}<Icon name="arrowRight" size={20} />
              </Link>
              <a className="btn lg ghost" href="#how">Как это работает</a>
            </div>
            <div className="trust">
              <span><Icon name="check" size={18} />Звук не записывается</span>
              <span><Icon name="check" size={18} />Ребёнок всегда видит, что включено</span>
              <span><Icon name="check" size={18} />Распознавание без интернета</span>
            </div>
          </div>
          <PhoneMock />
        </section>

        <section id="how" className="section alt">
          <div className="wrap">
            <div className="section-head">
              <h2>Как это работает</h2>
              <p>Три шага, и вы узнаете о тревожном звуке за секунды, даже если ребёнок не может позвонить.</p>
            </div>
            <div className="grid-3">
              {STEPS.map((s, i) => (
                <div key={s.title} className="card step">
                  <span className="n">{i + 1}</span>
                  <div className="ico lg tone-brand" style={{ marginBottom: 16 }}><Icon name={s.icon} size={28} /></div>
                  <h3>{s.title}</h3>
                  <p className="muted" style={{ margin: 0 }}>{s.text}</p>
                </div>
              ))}
            </div>

            <h3 style={{ marginTop: 48 }}>Что распознаёт KidLink</h3>
            <div className="row">
              {REAL_EVENT_TYPES.map((t) => (
                <span key={t} className={`pill tone-${EVENT_LOOK[t].tone}`}><Icon name={EVENT_LOOK[t].icon} size={18} />{EVENT_TITLES[t]}</span>
              ))}
            </div>
          </div>
        </section>

        <section id="privacy" className="section">
          <div className="wrap">
            <div className="section-head">
              <span className="eyebrow"><Icon name="lock" size={16} />Приватность по умолчанию</span>
              <h2>Звук остаётся на телефоне</h2>
              <p>Мы спроектировали KidLink так, чтобы подслушать было невозможно технически, а не только запрещено правилами.</p>
            </div>
            <div className="flow">
              <div className="card">
                <div className="ico tone-brand" style={{ marginBottom: 12 }}><Icon name="phone" /></div>
                <h3>Телефон ребёнка</h3>
                <p className="muted small" style={{ margin: 0 }}>Микрофон → нейросеть → «был ли опасный звук?». Аудио стирается через ~1 секунду.</p>
              </div>
              <Icon name="arrowRight" size={28} className="arrow" />
              <div className="card tint">
                <div className="ico tone-ok" style={{ marginBottom: 12 }}><Icon name="shield" /></div>
                <h3>Только событие</h3>
                <p className="small" style={{ margin: 0 }}>Тип, уверенность, время. Около 100 байт. Аудио на сервер: <b>никогда</b>.</p>
              </div>
              <Icon name="arrowRight" size={28} className="arrow" />
              <div className="card">
                <div className="ico tone-accent" style={{ marginBottom: 12 }}><Icon name="bell" /></div>
                <h3>Кабинет родителя</h3>
                <p className="muted small" style={{ margin: 0 }}>Уведомление и история событий. Можно попросить живой звук: ребёнок решает сам.</p>
              </div>
            </div>

            <div className="card flat" style={{ marginTop: 32, overflowX: 'auto' }}>
              <table style={{ width: '100%', borderCollapse: 'collapse', minWidth: 560 }}>
                <caption className="sr">Сравнение KidLink с другими подходами</caption>
                <thead>
                  <tr style={{ textAlign: 'left' }}>
                    <th style={{ padding: 12 }} />
                    <th style={{ padding: 12 }} className="muted">Трекеры геолокации</th>
                    <th style={{ padding: 12 }} className="muted">Скрытое прослушивание</th>
                    <th style={{ padding: 12, color: 'var(--brand)' }}>KidLink</th>
                  </tr>
                </thead>
                <tbody>
                  {[
                    ['Видно, что происходит рядом', 'нет', 'да', 'да, по событиям'],
                    ['Ребёнок знает, что включено', 'частично', 'нет', 'всегда'],
                    ['Аудио уходит на сервер', '—', 'да', 'никогда'],
                    ['Не требует внимания родителя', 'да', 'нет', 'да'],
                  ].map(([k, a, b, c]) => (
                    <tr key={k} style={{ borderTop: '1px solid var(--line)' }}>
                      <th scope="row" style={{ padding: 12, textAlign: 'left' }}>{k}</th>
                      <td style={{ padding: 12 }} className="muted">{a}</td>
                      <td style={{ padding: 12 }} className="muted">{b}</td>
                      <td style={{ padding: 12, fontWeight: 800, color: 'var(--brand)' }}>{c}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </section>

        <section id="who" className="section alt">
          <div className="wrap">
            <div className="section-head">
              <h2>Для кого KidLink</h2>
              <p>Для всех, кто не может быть рядом каждую минуту, но хочет узнать вовремя.</p>
            </div>
            <div className="grid-2">
              {AUDIENCE.map((a) => (
                <div key={a.title} className="card" style={{ display: 'flex', gap: 16 }}>
                  <div className="ico lg tone-accent"><Icon name={a.icon} size={26} /></div>
                  <div>
                    <h3>{a.title} {a.soon && <span className="badge tone-muted">СКОРО</span>}</h3>
                    <p className="muted" style={{ margin: 0 }}>{a.text}</p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        </section>

        <section id="price" className="section">
          <div className="wrap">
            <div className="section-head center">
              <h2>Тарифы</h2>
              <p>На время пилота все возможности бесплатны. Цены ниже ориентировочные.</p>
            </div>
            <div className="grid-3">
              <div className="card price">
                <h3>Старт</h3>
                <div className="amount">0 ₸</div>
                <p className="muted">Чтобы попробовать</p>
                <ul>
                  {['1 ребёнок', 'События в реальном времени', 'История 7 дней', 'Живой звук по согласию'].map((x) => <li key={x}><Icon name="check" size={18} />{x}</li>)}
                </ul>
                <Link className="btn ghost" href="/login/?mode=up" style={{ marginTop: 'auto' }}>Начать</Link>
              </div>
              <div className="card price featured">
                <h3>Семья <span className="badge tone-brand">ПОПУЛЯРНЫЙ</span></h3>
                <div className="amount">990 ₸<span className="muted" style={{ fontSize: 16, fontWeight: 600 }}> / мес</span></div>
                <p className="muted">После пилота</p>
                <ul>
                  {['До 5 детей', 'Push-уведомления на телефон', 'История 90 дней', 'Второй родитель или бабушка', 'Отчёт «как прошла неделя»'].map((x) => <li key={x}><Icon name="check" size={18} />{x}</li>)}
                </ul>
                <Link className="btn" href="/login/?mode=up" style={{ marginTop: 'auto' }}>Попробовать бесплатно</Link>
              </div>
              <div className="card price">
                <h3>Организациям</h3>
                <div className="amount" style={{ fontSize: 28 }}>По запросу</div>
                <p className="muted">Школы, центры, лагеря</p>
                <ul>
                  {['Панель для персонала', 'Оплата за устройство', 'Журнал событий для отчётности', 'Пилот бесплатно'].map((x) => <li key={x}><Icon name="check" size={18} />{x}</li>)}
                </ul>
                <a className="btn ghost" href="#faq" style={{ marginTop: 'auto' }}>Обсудить пилот</a>
              </div>
            </div>
          </div>
        </section>

        <section id="faq" className="section alt">
          <div className="wrap" style={{ maxWidth: 800 }}>
            <div className="section-head"><h2>Частые вопросы</h2></div>
            {FAQ.map((f) => (
              <details key={f.q} className="faq">
                <summary>{f.q}<Icon name="chevronDown" /></summary>
                <p>{f.a}</p>
              </details>
            ))}
          </div>
        </section>

        <section className="section">
          <div className="wrap">
            <div className="cta-band">
              <h2>Узнайте вовремя. Не нарушая доверия.</h2>
              <p style={{ opacity: .9, maxWidth: 560, margin: '0 auto 24px' }}>Регистрация занимает минуту. Привязка телефона ребёнка: один код.</p>
              <Link className="btn lg" href={signedIn ? '/dashboard/' : '/login/?mode=up'}>
                {signedIn ? 'Открыть кабинет' : 'Создать аккаунт родителя'}<Icon name="arrowRight" size={20} />
              </Link>
            </div>
          </div>
        </section>
      </main>

      <footer className="wrap footer">
        <div className="row" style={{ justifyContent: 'space-between' }}>
          <Brand />
          <Link href="/privacy/">Политика приватности</Link>
        </div>
        <p>KidLink помогает заметить опасный звук, но не заменяет присмотр за ребёнком и может ошибаться. Отсутствие событий не гарантирует безопасность.</p>
        <p>© 2026 KidLink</p>
      </footer>
    </>
  );
}
