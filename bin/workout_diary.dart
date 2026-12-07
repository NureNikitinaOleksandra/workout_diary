import 'package:workout_diary/wellbeing.dart';
import 'package:workout_diary/workout_data.dart' show rawWorkoutRecords;
import 'package:workout_diary/workout_entry.dart';

/// Точка входу застосунку (ЛР 2, перевірка моделі, кешу і Set).
void main() {
  final entries = <WorkoutEntry>[];
  final errors = <String>[];

  for (var i = 0; i < rawWorkoutRecords.length; i++) {
    try {
      entries.add(WorkoutEntry.fromCsv(rawWorkoutRecords[i]));
    } on FormatException catch (e) {
      errors.add('Рядок ${i + 1}: ${e.message}');
    }
  }

  print('Успішно створено об\'єктів WorkoutEntry: ${entries.length}');
  print('Відхилено конструктором fromCsv: ${errors.length}');
  for (final error in errors) {
    print('  - $error');
  }

  if (entries.isNotEmpty) {
    final sample = entries.first;
    print('\nПриклад об\'єкта (toString): $sample');
    print(
      'Обчислювані властивості: speed=${sample.speedKmh.toStringAsFixed(1)} км/год, '
      'pace=${sample.paceMinPerKm?.toStringAsFixed(2) ?? "н/д"} хв/км, '
      'вік=${sample.ageInDays()} дн.',
    );
    print(
      'Порада за самопочуттям (${sample.feeling}): '
      '${sample.feeling.loadAdvice()}',
    );
  }

  // Перевірка фабричного конструктора кешування
  WorkoutEntry.clearCache();
  final cachedFirst = WorkoutEntry.cached(
    date: DateTime(2026, 11, 2),
    activity: 'Біг',
    durationMin: 42,
    distanceKm: 7.2,
    pulse: 154,
    feeling: Wellbeing.good,
  );
  final cachedSecond = WorkoutEntry.cached(
    date: DateTime(2026, 11, 2),
    activity: 'Біг',
    durationMin: 42,
    distanceKm: 7.2,
    pulse: 154,
    feeling: Wellbeing.good,
  );
  print('\n--- Фабрика WorkoutEntry.cached ---');
  print(
    'identical(cachedFirst, cachedSecond): '
    '${identical(cachedFirst, cachedSecond)}',
  );
  print('Розмір кешу: ${WorkoutEntry.cacheSize}');

  // Експеримент із Set<WorkoutEntry>, == і hashCode
  final firstCopy = WorkoutEntry(
    date: DateTime(2026, 11, 10),
    activity: 'Біг',
    durationMin: 30,
    distanceKm: 5.1,
    pulse: 161,
    feeling: Wellbeing.satisfactory,
  );
  final secondCopy = WorkoutEntry(
    date: DateTime(2026, 11, 10),
    activity: 'Біг',
    durationMin: 30,
    distanceKm: 5.1,
    pulse: 161,
    feeling: Wellbeing.satisfactory,
  );
  final uniqueEntries = <WorkoutEntry>{firstCopy, secondCopy};

  print('\n--- Експеримент із Set<WorkoutEntry> ---');
  print('firstCopy == secondCopy: ${firstCopy == secondCopy}');
  print(
    'hashCode 1: ${firstCopy.hashCode}, hashCode 2: ${secondCopy.hashCode}',
  );
  print('Розмір Set із двома однаковими об\'єктами: ${uniqueEntries.length}');
}
