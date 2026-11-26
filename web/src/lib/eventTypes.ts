// Идентификаторы совпадают с firestore.rules и lib/core/event_types.dart.
export type EventType = 'scream' | 'crying' | 'glass' | 'alarm' | 'gunshot' | 'impact' | 'test';

export const EVENT_TITLES: Record<EventType, string> = {
  scream: 'Крик',
  crying: 'Плач',
  glass: 'Звук разбитого стекла',
  alarm: 'Сирена или сигнализация',
  gunshot: 'Громкий хлопок или выстрел',
  impact: 'Сильный удар или грохот',
  test: 'ТЕСТ (не результат распознавания)',
};

export function eventTitle(type: string): string {
  return (EVENT_TITLES as Record<string, string>)[type] ?? 'Неизвестный тип';
}
