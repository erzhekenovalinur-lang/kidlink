import type { IconName } from '@/components/Icon';

// Идентификаторы совпадают с firestore.rules и lib/core/event_types.dart.
export type EventType = 'scream' | 'crying' | 'glass' | 'alarm' | 'gunshot' | 'impact' | 'checkin' | 'help' | 'test';
export type Tone = 'danger' | 'warn' | 'accent' | 'muted' | 'ok';

export const EVENT_TITLES: Record<EventType, string> = {
  scream: 'Крик',
  crying: 'Плач',
  glass: 'Звук разбитого стекла',
  alarm: 'Сирена или сигнализация',
  gunshot: 'Громкий хлопок или выстрел',
  impact: 'Сильный удар или грохот',
  checkin: 'Всё хорошо',
  help: 'Нужна помощь',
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
  checkin: { icon: 'heart', tone: 'ok' },
  help: { icon: 'sos', tone: 'danger' },
  test: { icon: 'flask', tone: 'muted' },
};

/** Звуки, которые распознаёт нейросеть. */
export const SOUND_TYPES: EventType[] = ['scream', 'crying', 'glass', 'alarm', 'gunshot', 'impact'];
/** Сигналы, которые ребёнок отправляет сам кнопкой (не распознавание). */
export const SIGNAL_TYPES: EventType[] = ['checkin', 'help'];
export const isSignal = (type: string) => (SIGNAL_TYPES as string[]).includes(type);
/** Всё, кроме теста: для фильтров ленты. */
export const REAL_EVENT_TYPES: EventType[] = [...SIGNAL_TYPES, ...SOUND_TYPES];

export function eventTitle(type: string): string {
  return (EVENT_TITLES as Record<string, string>)[type] ?? 'Неизвестный тип';
}

export function eventLook(type: string): { icon: IconName; tone: Tone } {
  return (EVENT_LOOK as Record<string, { icon: IconName; tone: Tone }>)[type] ?? { icon: 'bell', tone: 'muted' };
}
