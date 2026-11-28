import type { IconName } from '@/components/Icon';

// Идентификаторы совпадают с firestore.rules и lib/core/event_types.dart.
export type EventType = 'scream' | 'crying' | 'glass' | 'alarm' | 'gunshot' | 'impact' | 'test';
export type Tone = 'danger' | 'warn' | 'accent' | 'muted';

export const EVENT_TITLES: Record<EventType, string> = {
  scream: 'Крик',
  crying: 'Плач',
  glass: 'Звук разбитого стекла',
  alarm: 'Сирена или сигнализация',
  gunshot: 'Громкий хлопок или выстрел',
  impact: 'Сильный удар или грохот',
  test: 'ТЕСТ (не результат распознавания)',
};

/** Внешний вид события: иконка и цветовой тон (классы .tone-* в globals.css). */
export const EVENT_LOOK: Record<EventType, { icon: IconName; tone: Tone }> = {
  scream: { icon: 'scream', tone: 'danger' },
  crying: { icon: 'crying', tone: 'accent' },
  glass: { icon: 'glass', tone: 'danger' },
  alarm: { icon: 'siren', tone: 'warn' },
  gunshot: { icon: 'bang', tone: 'danger' },
  impact: { icon: 'impact', tone: 'warn' },
  test: { icon: 'flask', tone: 'muted' },
};

export const REAL_EVENT_TYPES = (Object.keys(EVENT_TITLES) as EventType[]).filter((t) => t !== 'test');

export function eventTitle(type: string): string {
  return (EVENT_TITLES as Record<string, string>)[type] ?? 'Неизвестный тип';
}

export function eventLook(type: string): { icon: IconName; tone: Tone } {
  return (EVENT_LOOK as Record<string, { icon: IconName; tone: Tone }>)[type] ?? { icon: 'bell', tone: 'muted' };
}
