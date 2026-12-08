import 'package:workout_diary/activity_session.dart';
import 'package:workout_diary/repository.dart';
import 'package:workout_diary/wellbeing.dart';
import 'package:workout_diary/workout_analytics.dart';
import 'package:workout_diary/workout_data.dart' show rawWorkoutRecords;
import 'package:workout_diary/workout_entry.dart';

/// Кількість перших сесій, що виводяться для детального звіту в консоль.
const int _previewSessionsLimit = 5;

/// Точка входу консольного застосунку «Щоденник тренувань» (ЛР 2).
void main() {
  // 1. Імпорт CSV через функцію, що повертає Record, та його деструктуризація
  final (:entries, :errors) = importWorkoutsFromCsv(rawWorkoutRecords);

  print('Імпортовано записів WorkoutEntry: ${entries.length}');
  print('Відхилено рядків: ${errors.length}');
  for (final error in errors) {
    print('  - $error');
  }

  // 2. Збереження узагальненим сховищем Repository<WorkoutEntry>
  final repository = Repository<WorkoutEntry>()..addAll(entries);
  final recoveryEntry = WorkoutEntry.recovery(
    date: DateTime(2026, 11, 29),
    durationMin: 25,
    pulse: 98,
    feeling: Wellbeing.excellent,
  );
  repository.add(recoveryEntry);

  final found = repository.findById(recoveryEntry.id);
  final excellentCount = repository
      .where((e) => e.feeling == Wellbeing.excellent)
      .length;

  print('\n--- Узагальнене сховище Repository<WorkoutEntry> ---');
  print('Усього унікальних записів: ${repository.length}');
  print('Пошук за id (${recoveryEntry.id}):${found != null}');
  print('Тренувань із самопочуттям "Відмінно": $excellentCount');

  // 3. Деструктуризація зведеного запису WorkoutSummary
  final (
    :count,
    :totalDurationMin,
    :totalDistanceKm,
    :averagePulse,
    :maxDurationMin,
    :longestWorkout,
    :averageCalories,
  ) = computeWorkoutSummary(
    repository.all,
  );

  print('\n--- Зведена статистика (Record) ---');
  print(
    'Кількість: $count, час: $totalDurationMin хв '
    '(макс: $maxDurationMin хв), дистанція: ${totalDistanceKm.toStringAsFixed(1)} км',
  );
  print(
    'Середній пульс: ${averagePulse.toStringAsFixed(1)} уд/хв, '
    'середні витрати: ${averageCalories.toStringAsFixed(0)} ккал',
  );
  if (longestWorkout != null) {
    print('Найдовше тренування: $longestWorkout');
  }

  // 4. Запечатана ієрархія ActivitySession та зіставлення зі зразком (when)
  final sessions = [
    for (final entry in repository.all) ActivitySession.fromEntry(entry),
  ];

  print('\n--- Аналіз навантаження (sealed + when) ---');
  for (final session in sessions.take(_previewSessionsLimit)) {
    final loadNote = evaluateSessionLoad(session);
    final restHours = recommendedRestHours(session);
    print(
      '  • ${session.categoryTitle}: $loadNote (відпочинок $restHours год)',
    );
  }

  // 5. Демонстрація кешування та контракту == / hashCode у Set
  final cachedFirst = WorkoutEntry.cached(
    date: DateTime(2026, 12, 1),
    activity: 'Біг',
    durationMin: 35,
    distanceKm: 6.0,
    pulse: 150,
    feeling: Wellbeing.good,
  );
  final cachedSecond = WorkoutEntry.cached(
    date: DateTime(2026, 12, 1),
    activity: '  біг ',
    durationMin: 35,
    distanceKm: 6.0,
    pulse: 150,
    feeling: Wellbeing.good,
  );
  final uniqueEntries = <WorkoutEntry>{cachedFirst, cachedSecond};

  print('\n--- Кеш та рівність у Set ---');
  print(
    'identical(cachedFirst, cachedSecond): ${identical(cachedFirst, cachedSecond)}',
  );
  print('Розмір Set<WorkoutEntry>: ${uniqueEntries.length}');
}
