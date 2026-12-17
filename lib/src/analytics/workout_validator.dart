import '../models/workout_data.dart';

/// Перевіряє логічну коректність полів тренування [entry] відносно [referenceDate].
///
/// Повертає список текстових описів порушень. Порожній список означає,
/// що запис повністю задовольняє обмеження предметної області.
List<String> validateWorkout(WorkoutEntry entry, {DateTime? referenceDate}) {
  final violations = <String>[];
  final now = referenceDate ?? DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final entryDay = DateTime.utc(
    entry.date.year,
    entry.date.month,
    entry.date.day,
  );

  if (entryDay.isAfter(today)) {
    violations.add('Дата тренування не може бути в майбутньому');
  }

  if (entry.durationMin < minDurationMin ||
      entry.durationMin > maxDurationMin) {
    violations.add(
      'Тривалість ${entry.durationMin} хв виходить за межі '
      '$minDurationMin–$maxDurationMin хв',
    );
  }

  if (entry.distanceKm < minDistanceKm || entry.distanceKm > maxDistanceKm) {
    violations.add(
      'Дистанція ${entry.distanceKm} км виходить за межі '
      '$minDistanceKm–$maxDistanceKm км',
    );
  }

  if (entry.pulse < minPulse || entry.pulse > maxPulse) {
    violations.add(
      'Пульс ${entry.pulse} уд/хв виходить за межі '
      '$minPulse–$maxPulse уд/хв',
    );
  }

  if (!allowedFeelings.contains(entry.feeling)) {
    violations.add(
      'Невідома оцінка самопочуття "${entry.feeling}" '
      '(допустимі: ${allowedFeelings.join(', ')})',
    );
  }

  return violations;
}

/// Обчислює вік тренування [entry] у повних календарних днях відносно [referenceDate].
///
/// Від’ємне значення означає, що дата тренування ще не настала.
int workoutAgeInDays(WorkoutEntry entry, {DateTime? referenceDate}) {
  final now = referenceDate ?? DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final entryDay = DateTime.utc(
    entry.date.year,
    entry.date.month,
    entry.date.day,
  );
  final diff = today.difference(entryDay);
  return diff.inDays;
}

/// Повертає текстовий опис давності тренування за кількістю днів [ageDays].
String formatWorkoutAge(int ageDays) {
  if (ageDays < 0) {
    return 'через ${ageDays.abs()} дн.';
  }
  if (ageDays == 0) {
    return 'сьогодні';
  }
  return '$ageDays дн. тому';
}
