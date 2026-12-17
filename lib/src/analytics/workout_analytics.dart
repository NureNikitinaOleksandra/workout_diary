import '../models/activity_session.dart';
import '../models/wellbeing.dart';
import '../models/workout_entry.dart';
import 'workout_extensions.dart';

/// Кількість хвилин в одній годині для обчислення середньої швидкості.
const int minutesPerHour = 60;

/// Порогова тривалість (хв) для відбору тривалих тренувань за замовчуванням.
const int defaultLongWorkoutMin = 45;

/// Пороговий пульс (уд/хв) для відбору інтенсивних тренувань за замовчуванням.
const int defaultHighPulseThreshold = 155;

/// Пороговий пульс (уд/хв) для тривалого силового навантаження.
const int _moderateStrengthPulseThreshold = 135;

/// Поріг довгої кардіодистанції (км).
const double _longCardioDistanceKm = 7.0;

/// Поріг тривалого силового тренування (хв).
const int _longStrengthMinutes = 60;

/// Запис із результатами імпорту CSV-рядків: валідні об'єкти та описи помилок.
typedef CsvImportReport = ({List<WorkoutEntry> entries, List<String> errors});

/// Агрегована статистика за колекцією об'єктів [WorkoutEntry].
typedef WorkoutSummary = ({
  int count,
  int totalDurationMin,
  double totalDistanceKm,
  double averagePulse,
  int maxDurationMin,
  WorkoutEntry? longestWorkout,
  double averageCalories,
});

/// Показник середньої швидкості для окремого дистанційного тренування.
typedef WorkoutSpeedItem = ({DateTime date, String activity, double speedKmh});

/// Розбирає послідовність сирих CSV-рядків [rawLines] і повертає запис
/// із переліком коректних [WorkoutEntry] та журналом відхилених рядків.
CsvImportReport importWorkoutsFromCsv(Iterable<String> rawLines) {
  final entries = <WorkoutEntry>[];
  final errors = <String>[];

  for (final (index, line) in rawLines.indexed) {
    try {
      entries.add(WorkoutEntry.fromCsv(line));
    } on FormatException catch (error) {
      errors.add('Рядок ${index + 1}: ${error.message}');
    }
  }

  return (entries: entries, errors: errors);
}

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
          speedKmh: entry.speedKmh,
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

/// Обчислює зведені статистичні показники для колекції [entries]
/// та повертає їх у вигляді іменованого запису [WorkoutSummary].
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
      averageCalories: 0.0,
    );
  }

  final totalDurationMin = list
      .map((entry) => entry.durationMin)
      .fold<int>(0, (sum, minutes) => sum + minutes);

  final totalDistanceKm = list
      .map((entry) => entry.distanceKm)
      .fold<double>(0.0, (sum, km) => sum + km);

  final averagePulse = list.map((entry) => entry.pulse).averageOrZero();

  final maxDurationMin = list
      .map((entry) => entry.durationMin)
      .fold<int>(0, (maxVal, minutes) => minutes > maxVal ? minutes : maxVal);

  final longestWorkout = list
      .where((entry) => entry.durationMin == maxDurationMin)
      .firstOrNull;

  final averageCalories = list
      .map((entry) => ActivitySession.fromEntry(entry).estimateCalories())
      .averageOrZero();

  return (
    count: list.length,
    totalDurationMin: totalDurationMin,
    totalDistanceKm: totalDistanceKm,
    averagePulse: averagePulse,
    maxDurationMin: maxDurationMin,
    longestWorkout: longestWorkout,
    averageCalories: averageCalories,
  );
}

/// Оцінює рівень навантаження сесії [session] за допомогою об’єктних зразків
/// та охоронців `when` у вичерпному `switch`-виразі.
String evaluateSessionLoad(ActivitySession session) => switch (session) {
  CardioSession(:final pulse, :final distanceKm)
      when pulse >= defaultHighPulseThreshold &&
          distanceKm >= _longCardioDistanceKm =>
    'Високе кардіонавантаження: потрібне посилене відновлення',
  CardioSession(:final feeling) when feeling == Wellbeing.fatigue =>
    'Втома під час кардіо: варто знизити темп наступного разу',
  CardioSession() => 'Стандартне кардіотренування в межах норми',
  StrengthSession(:final durationMin, :final pulse)
      when durationMin >= _longStrengthMinutes &&
          pulse >= _moderateStrengthPulseThreshold =>
    'Тривале силове навантаження: додайте день відпочинку',
  StrengthSession() => 'Збалансоване силове заняття',
  RecoverySession() => 'Легке відновлювальне заняття без перевантаження',
};
