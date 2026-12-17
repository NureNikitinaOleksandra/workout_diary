import '../models/workout_data.dart';

/// Регулярний вираз для перевірки формату дати РРРР-ММ-ДД з іменованими групами.
final RegExp _isoDatePattern = RegExp(
  r'^(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})$',
);

/// Повертає дату [DateTime], якщо [rawDate] відповідає формату РРРР-ММ-ДД
/// і позначає реальний календарний день, або `null` у разі помилки.
DateTime? parseDateStrict(String rawDate) {
  final trimmed = rawDate.trim();
  final match = _isoDatePattern.firstMatch(trimmed);
  if (match == null) {
    return null;
  }

  final year = int.tryParse(match.namedGroup('year') ?? '');
  final month = int.tryParse(match.namedGroup('month') ?? '');
  final day = int.tryParse(match.namedGroup('day') ?? '');
  if (year == null || month == null || day == null) {
    return null;
  }

  if (month < minMonth || month > maxMonth || day < minDay || day > maxDay) {
    return null;
  }

  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    return null;
  }

  return parsed;
}

/// Маскує рік у рядку дати [rawDate] за допомогою [RegExp.replaceAllMapped],
/// залишаючи видимими лише місяць і день (наприклад, `****-11-02`).
String maskDateYear(String rawDate) {
  return rawDate.trim().replaceAllMapped(_isoDatePattern, (match) {
    if (match is RegExpMatch) {
      final month = match.namedGroup('month') ?? '00';
      final day = match.namedGroup('day') ?? '00';
      return '****-$month-$day';
    }
    return match.group(0) ?? rawDate;
  });
}

/// Безпечно розбирає CSV-подібний рядок [line] у запис [WorkoutEntry].
///
/// Повертає [WorkoutParseResult], де заповнено або [entry], або опис [error].
WorkoutParseResult parseWorkoutLine(String line) {
  final parts = line.split(csvDelimiter);
  if (parts.length != expectedCsvFieldCount) {
    return (
      entry: null,
      error:
          'Очікувалося $expectedCsvFieldCount полів, отримано ${parts.length}',
    );
  }

  final rawDate = parts[0].trim();
  final activity = parts[1].trim();
  final rawDuration = parts[2].trim();
  final rawDistance = parts[3].trim();
  final rawPulse = parts[4].trim();
  final feeling = parts[5].trim();

  final date = parseDateStrict(rawDate);
  if (date == null) {
    return (
      entry: null,
      error: 'Некоректна дата "$rawDate" (очікується реальна дата РРРР-ММ-ДД)',
    );
  }

  if (activity.isEmpty) {
    return (entry: null, error: 'Порожній вид активності');
  }

  final durationMin = int.tryParse(rawDuration);
  if (durationMin == null) {
    return (
      entry: null,
      error: 'Некоректне ціле число тривалості "$rawDuration"',
    );
  }

  final distanceKm = double.tryParse(rawDistance);
  if (distanceKm == null) {
    return (entry: null, error: 'Некоректне число дистанції "$rawDistance"');
  }

  final pulse = int.tryParse(rawPulse);
  if (pulse == null) {
    return (entry: null, error: 'Некоректне ціле число пульсу "$rawPulse"');
  }

  if (feeling.isEmpty) {
    return (entry: null, error: 'Порожнє поле самопочуття');
  }

  return (
    entry: (
      date: date,
      activity: activity,
      durationMin: durationMin,
      distanceKm: distanceKm,
      pulse: pulse,
      feeling: feeling,
    ),
    error: null,
  );
}
