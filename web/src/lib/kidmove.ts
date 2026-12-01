// Упражнения игры-зарядки KidMove. Совпадает с lib/core/kidmove.dart и правилами Firestore (workouts.exercise).

export interface MoveExercise { emoji: string; title: string; countLabel: string }

export const MOVE_EXERCISES: Record<string, MoveExercise> = {
  raise: { emoji: '🙆', title: 'Руки в стороны', countLabel: 'целей' },
  up: { emoji: '🙌', title: 'Тянемся вверх', countLabel: 'целей' },
  curl: { emoji: '💪', title: 'Сгибание локтя', countLabel: 'повторов' },
  squat: { emoji: '🏋️', title: 'Приседания', countLabel: 'повторов' },
  knee: { emoji: '🦵', title: 'Подъём колена', countLabel: 'повторов' },
  bend: { emoji: '🧍', title: 'Наклоны в стороны', countLabel: 'повторов' },
  balance: { emoji: '🧘', title: 'Баланс', countLabel: 'стоек' },
};

export const moveExercise = (id: string): MoveExercise =>
  MOVE_EXERCISES[id] ?? { emoji: '🏃', title: 'Упражнение', countLabel: 'повторов' };

export const MOVE_MODES: Record<string, string> = { right: 'правая', left: 'левая', both: 'обе' };

/** Упражнения, где выбирается сторона (рука или нога). */
export const SIDED = new Set(['raise', 'up', 'curl', 'knee']);
