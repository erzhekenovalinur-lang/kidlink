import Icon from './Icon';
import { eventLook, eventTitle, isSignal } from '@/lib/eventTypes';
import { locCaption, mapUrl, type EventRec } from '@/lib/repo';

export function timeLabel(d: Date | null): string {
  return d ? d.toLocaleTimeString('ru-RU', { hour: '2-digit', minute: '2-digit' }) : '…';
}

/** Строка ленты событий. childName показываем, когда детей несколько. */
export default function EventItem({ e, childName, onSeen }: { e: EventRec; childName?: string; onSeen?: () => void }) {
  const look = eventLook(e.type);
  const pct = Math.round(e.confidence * 100);
  const signal = isSignal(e.type);
  return (
    <li className={`${e.seen ? '' : 'unseen'}${e.type === 'help' ? ' help' : ''}`} onClick={!e.seen ? onSeen : undefined}
      tabIndex={!e.seen && onSeen ? 0 : undefined}
      onKeyDown={(k) => { if (!e.seen && onSeen && (k.key === 'Enter' || k.key === ' ')) { k.preventDefault(); onSeen(); } }}
      aria-label={`${eventTitle(e.type)}${e.seen ? '' : ', новое'}`}>
      <span className={`ico tone-${look.tone}`}><Icon name={look.icon} /></span>
      <div style={{ minWidth: 0 }}>
        <div className="t">
          {e.isTest && <span className="badge tone-muted" style={{ marginRight: 8 }}>ТЕСТ</span>}
          {e.isTest ? 'Тестовое событие' : eventTitle(e.type)}
        </div>
        <div className="meta">
          {childName && <>{childName} · </>}
          {e.isTest ? 'проверка доставки, не распознавание' : signal ? 'ребёнок нажал кнопку сам' : <>уверенность {pct}%{e.label && <> · модель: {e.label}</>}</>}
        </div>
        {e.loc && (
          <a className="maplink" href={mapUrl(e.loc)} target="_blank" rel="noopener noreferrer" onClick={(ev) => ev.stopPropagation()}>
            <Icon name="pin" size={16} />На карте{locCaption(e.loc) && <> · {locCaption(e.loc)}</>}
          </a>
        )}
        {!e.isTest && !signal && <div className={`conf tone-${look.tone}`} style={{ background: 'var(--surface-2)' }}><i style={{ width: `${pct}%` }} /></div>}
      </div>
      <span className="time">{timeLabel(e.createdAt)}{!e.seen && <><br /><span className="pill tone-accent" style={{ padding: '2px 8px', fontSize: 12 }}>новое</span></>}</span>
    </li>
  );
}
