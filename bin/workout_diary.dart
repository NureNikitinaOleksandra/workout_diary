import 'package:workout_diary/workout_analytics.dart';
import 'package:workout_diary/workout_data.dart';
import 'package:workout_diary/workout_parser.dart';
import 'package:workout_diary/workout_validator.dart';

/// Точка входу застосунку (валідація, арифметика дат, замикання, конвеєри).
void main() {
  final referenceDate = DateTime.now();
  final parsedEntries = <WorkoutEntry>[];
  final parseErrors = <String>[];

  for (var i = 0; i < rawWorkoutRecords.length; i++) {
    final result = parseWorkoutLine(rawWorkoutRecords[i]);
    final entry = result.entry;
    final error = result.error;

    if (entry != null) {
      parsedEntries.add(entry);
    } else if (error != null) {
      parseErrors.add('Рядок ${i + 1}: $error');
    }
  }

  final trackValidation = createValidationCounter();
  var validationStats = (total: 0, valid: 0, invalid: 0);
  final validEntries = <WorkoutEntry>[];
  final validationErrors = <String>[];

  for (final entry in parsedEntries) {
    final violations = validateWorkout(entry, referenceDate: referenceDate);
    final isValid = violations.isEmpty;
    validationStats = trackValidation(isValid: isValid);

    if (isValid) {
      validEntries.add(entry);
    } else {
      final dateLabel = entry.date.toIso8601String().substring(0, 10);
      validationErrors.add(
        '$dateLabel (${entry.activity}): ${violations.join('; ')}',
      );
    }
  }

  print('Помилки парсингу: ${parseErrors.length}');
  print(
    'Перевірено валідатором: ${validationStats.total} '
    '(валідних: ${validationStats.valid}, '
    'з порушеннями: ${validationStats.invalid})',
  );
  for (final err in validationErrors) {
    print('  - $err');
  }

  final summary = computeWorkoutSummary(validEntries);
  final highPulse = filterHighPulseWorkouts(validEntries);
  final longDistance = totalDistanceForLongWorkouts(validEntries);
  final speeds = calculateWorkoutSpeeds(validEntries);

  print('\n--- Зведення за валідними тренуваннями ---');
  print('Кількість: ${summary.count}');
  print('Сумарний час: ${summary.totalDurationMin} хв');
  print('Сумарна дистанція: ${summary.totalDistanceKm.toStringAsFixed(1)} км');
  print('Середній пульс: ${summary.averagePulse.toStringAsFixed(1)} уд/хв');
  print('Дистанція тренувань >= 45 хв: ${longDistance.toStringAsFixed(1)} км');
  print('Тренувань із пульсом >= 155 уд/хв: ${highPulse.length}');

  final longest = summary.longestWorkout;
  if (longest != null) {
    final age = workoutAgeInDays(longest, referenceDate: referenceDate);
    print(
      'Найдовше тренування: ${longest.activity}, ${longest.durationMin} хв '
      '(${formatWorkoutAge(age)})',
    );
  }

  print('Швидкість на дистанційних тренуваннях (${speeds.length} шт.):');
  for (final item in speeds.take(3)) {
    final dateStr = maskDateYear(item.date.toIso8601String().substring(0, 10));
    print(
      '  $dateStr ${item.activity}: ${item.speedKmh.toStringAsFixed(1)} км/год',
    );
  }
}
