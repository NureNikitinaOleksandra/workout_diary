import 'package:workout_diary/workout_analytics.dart';
import 'package:workout_diary/workout_data.dart';
import 'package:workout_diary/workout_parser.dart';
import 'package:workout_diary/workout_report.dart';
import 'package:workout_diary/workout_validator.dart';

/// Точка входу застосунку «Щоденник тренувань» (ЛР 1).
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
      validationErrors.add(
        '${formatIsoDate(entry.date)} (${entry.activity}): '
        '${violations.join('; ')}',
      );
    }
  }

  final report = formatWorkoutReport(
    validEntries: validEntries,
    parseErrors: parseErrors,
    validationErrors: validationErrors,
    validationStats: validationStats,
    referenceDate: referenceDate,
  );
  print(report);

  final byDateOldest = sortWorkouts(
    validEntries,
    sortBy: sortByDate,
    descending: false,
  );
  final byDateNewest = sortWorkouts(
    validEntries,
    sortBy: sortByDate,
    descending: true,
  );
  if (byDateOldest.isNotEmpty && byDateNewest.isNotEmpty) {
    print(
      'Період валідних записів (сортування за датою): '
      '${formatIsoDate(byDateOldest.first.date)} — '
      '${formatIsoDate(byDateNewest.first.date)}',
    );
  }
}
