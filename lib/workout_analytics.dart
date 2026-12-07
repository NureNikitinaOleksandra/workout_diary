import 'workout_data.dart';

/// Кількість хвилин в одній годині для обчислення середньої швидкості.
const int minutesPerHour = 60;

/// Порогова тривалість (хв) для відбору тривалих тренувань за замовчуванням.
const int defaultLongWorkoutMin = 45;

/// Пороговий пульс (уд/хв) для відбору інтенсивних тренувань за замовчуванням.
const int defaultHighPulseThreshold = 155;

/// Агрегована статистика за колекцією тренувань.
typedef WorkoutSummary = ({
  int count,
  int totalDurationMin,
  double totalDistanceKm,
  double averagePulse,
  int maxDurationMin,
  WorkoutEntry? longestWorkout,
});

/// Показник середньої швидкості для окремого дистанційного тренування.
typedef WorkoutSpeedItem = ({DateTime date, String activity, double speedKmh});

/// Повертає замикання-предикат для відбору тренувань тривалістю від [minMinutes] хв.
bool Function(WorkoutEntry) minDurationFilter(int minMinutes) {
  return (entry) => entry.durationMin >= minMinutes;
}

/// Повертає замикання-лічильник результатів логічної перевірки записів.
///
/// Зберігає кількість усіх перевірених, валідних та відхилених записів
/// між послідовними викликами.
({int total, int valid, int invalid}) Function({required bool isValid})
createValidationCounter() {
  var total = 0;
  var valid = 0;
  var invalid = 0;

  return ({required bool isValid}) {
    total++;
    if (isValid) {
      valid++;
    } else {
      invalid++;
    }
    return (total: total, valid: valid, invalid: invalid);
  };
}

/// Відбирає тренування із середнім пульсом не нижче [minPulseThreshold] уд/хв.
List<WorkoutEntry> filterHighPulseWorkouts(
  Iterable<WorkoutEntry> entries, {
  int minPulseThreshold = defaultHighPulseThreshold,
}) {
  return entries.where((entry) => entry.pulse >= minPulseThreshold).toList();
}

/// Обчислює середню швидкість (км/год) для тренувань із ненульовою дистанцією.
List<WorkoutSpeedItem> calculateWorkoutSpeeds(Iterable<WorkoutEntry> entries) {
  return entries
      .where((entry) => entry.distanceKm > 0 && entry.durationMin > 0)
      .map(
        (entry) => (
          date: entry.date,
          activity: entry.activity,
          speedKmh: entry.distanceKm / (entry.durationMin / minutesPerHour),
        ),
      )
      .toList();
}

/// Обчислює сумарну дистанцію (км) для тренувань тривалістю від [minMinutes] хв.
double totalDistanceForLongWorkouts(
  Iterable<WorkoutEntry> entries, {
  int minMinutes = defaultLongWorkoutMin,
}) {
  return entries
      .where(minDurationFilter(minMinutes))
      .map((entry) => entry.distanceKm)
      .fold<double>(0.0, (sum, km) => sum + km);
}

/// Обчислює зведені статистичні показники для колекції [entries].
WorkoutSummary computeWorkoutSummary(Iterable<WorkoutEntry> entries) {
  final list = entries.toList();
  if (list.isEmpty) {
    return (
      count: 0,
      totalDurationMin: 0,
      totalDistanceKm: 0.0,
      averagePulse: 0.0,
      maxDurationMin: 0,
      longestWorkout: null,
    );
  }

  final totalDurationMin = list
      .map((entry) => entry.durationMin)
      .fold<int>(0, (sum, minutes) => sum + minutes);

  final totalDistanceKm = list
      .map((entry) => entry.distanceKm)
      .fold<double>(0.0, (sum, km) => sum + km);

  final totalPulse = list
      .map((entry) => entry.pulse)
      .fold<int>(0, (sum, pulse) => sum + pulse);

  final maxDurationMin = list
      .map((entry) => entry.durationMin)
      .fold<int>(0, (maxVal, minutes) => minutes > maxVal ? minutes : maxVal);

  final longestWorkout = list
      .where((entry) => entry.durationMin == maxDurationMin)
      .firstOrNull;

  return (
    count: list.length,
    totalDurationMin: totalDurationMin,
    totalDistanceKm: totalDistanceKm,
    averagePulse: totalPulse / list.length,
    maxDurationMin: maxDurationMin,
    longestWorkout: longestWorkout,
  );
}
