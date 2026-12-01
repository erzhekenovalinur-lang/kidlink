/// Упражнения игры-зарядки KidMove (assets/kidmove/index.html).
/// Список id должен совпадать с правилами Firestore (workouts.exercise) и сайтом (web/src/lib/kidmove.ts).
class MoveExercise {
  const MoveExercise(this.emoji, this.title, this.countLabel);
  final String emoji;
  final String title;

  /// Как называется один «зачёт» в этом упражнении: «целей», «повторов», «стоек».
  final String countLabel;
}

const moveExercises = <String, MoveExercise>{
  'raise': MoveExercise('🙆', 'Руки в стороны', 'целей'),
  'up': MoveExercise('🙌', 'Тянемся вверх', 'целей'),
  'curl': MoveExercise('💪', 'Сгибание локтя', 'повторов'),
  'squat': MoveExercise('🏋️', 'Приседания', 'повторов'),
  'knee': MoveExercise('🦵', 'Подъём колена', 'повторов'),
  'bend': MoveExercise('🧍', 'Наклоны в стороны', 'повторов'),
  'balance': MoveExercise('🧘', 'Баланс', 'стоек'),
};

MoveExercise moveExercise(String id) => moveExercises[id] ?? const MoveExercise('🏃', 'Упражнение', 'повторов');

const moveModes = {'right': 'правая', 'left': 'левая', 'both': 'обе'};

/// Упражнения, где выбирается сторона (рука или нога).
const sidedExercises = {'raise', 'up', 'curl', 'knee'};
