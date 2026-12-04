import 'package:workout_diary/workout_data.dart';
import 'package:workout_diary/workout_parser.dart';

/// Точка входу застосунку (перевірка парсера та маскування дат).
void main() {
  final parsedEntries = <WorkoutEntry>[];
  final parseErrors = <String>[];

  for (var i = 0; i < rawWorkoutRecords.length; i++) {
    final rawLine = rawWorkoutRecords[i];
    final result = parseWorkoutLine(rawLine);
    final entry = result.entry;
    final error = result.error;

    if (entry != null) {
      parsedEntries.add(entry);
    } else if (error != null) {
      parseErrors.add('Рядок ${i + 1}: $error');
    }
  }

  print('Успішно розібрано: ${parsedEntries.length} записів');
  print('Відхилено парсером: ${parseErrors.length} рядків');
  for (final err in parseErrors) {
    print('  - $err');
  }

  if (parsedEntries.isNotEmpty) {
    final first = parsedEntries.first;
    final isoDate =
        '${first.date.year.toString().padLeft(4, '0')}-'
        '${first.date.month.toString().padLeft(2, '0')}-'
        '${first.date.day.toString().padLeft(2, '0')}';
    print('Приклад маскування дати: $isoDate -> ${maskDateYear(isoDate)}');
  }
}
