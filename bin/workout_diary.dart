import 'package:workout_diary/activity_session.dart';
import 'package:workout_diary/wellbeing.dart';
import 'package:workout_diary/workout_data.dart' show rawWorkoutRecords;
import 'package:workout_diary/workout_entry.dart';
import 'package:workout_diary/workout_extensions.dart';

/// Точка входу застосунку (ЛР 2, первинний конструктор, sealed, mixin, extension).
void main() {
  final entries = <WorkoutEntry>[];
  for (final rawLine in rawWorkoutRecords) {
    try {
      entries.add(WorkoutEntry.fromCsv(rawLine));
    } on FormatException {
      // Пошкоджені рядки пропускаються; звіт про них буде у фінальному CLI.
    }
  }

  // Перетворення записів у запечатану ієрархію та додавання відновлювальної сесії
  final sessions = <ActivitySession>[
    for (final entry in entries) ActivitySession.fromEntry(entry),
    ActivitySession.fromEntry(
      WorkoutEntry.recovery(
        date: DateTime(2026, 11, 29),
        durationMin: 25,
        pulse: 98,
        feeling: Wellbeing.excellent,
      ),
    ),
  ];

  print('Сформовано сесій ActivitySession: ${sessions.length}');
  for (final session in sessions.take(5)) {
    final calories = session.estimateCalories().toStringAsFixed(0);
    final restHours = recommendedRestHours(session);
    print('  • $session -> ~$calories ккал, відпочинок: $restHours год');
  }

  // Перевірка методів розширення (DateTime та Iterable<num>)
  final avgCalories = sessions
      .map((s) => s.estimateCalories())
      .averageOrZero()
      .toStringAsFixed(1);
  final avgDuration = entries
      .map((e) => e.durationMin)
      .averageOrZero()
      .toStringAsFixed(1);
  print('\n--- Робота методів розширення ---');
  print('Середня тривалість (averageOrZero): $avgDuration хв');
  print('Середні витрати енергії: $avgCalories ккал');
  if (entries.isNotEmpty) {
    print(
      'Перший запис: ${entries.first.date.toIsoDate()} '
      '(вік: ${entries.first.ageInDays()} дн.)',
    );
  }
}
