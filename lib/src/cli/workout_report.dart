import '../analytics/workout_analytics.dart';
import '../analytics/workout_extensions.dart';
import '../analytics/workout_validator.dart' show formatWorkoutAge;
import '../models/workout_data.dart' show rawWorkoutRecords;
import '../models/workout_entry.dart';
import '../storage/workout_parser.dart' show maskDateYear;

/// Критерій сортування записів про тренування.
enum WorkoutSortBy {
  /// Сортування за календарною датою тренування.
  date('датою'),

  /// Сортування за тривалістю тренування у хвилинах.
  duration('тривалістю');

  const WorkoutSortBy(this.label);

  /// Назва критерію для підстановки в заголовок звіту.
  final String label;
}

/// Кількість записів у рейтингу звіту за замовчуванням.
const int defaultTopCount = 5;

/// Роздільник колонок у табличних рядках звіту за замовчуванням.
const String defaultColumnSeparator = ' | ';

/// Заголовок підсумкового звіту за замовчуванням.
const String defaultReportTitle = 'ЩОДЕННИК ТРЕНУВАНЬ — АНАЛІТИЧНИЙ ЗВІТ';

/// Розділювальна лінія секцій консольного звіту.
const String reportDivider =
    '============================================================';

/// Ширина колонки назви активності при форматуванні.
const int _activityColWidth = 10;

/// Ширина колонки оцінки самопочуття при форматуванні.
const int _feelingColWidth = 10;

/// Зведена статистика тренувань для окремого виду активності.
typedef ActivityGroupStats = ({
  String activity,
  int count,
  int totalDurationMin,
  double totalDistanceKm,
  double averagePulse,
});

/// Форматує [date] у рядок стандарту `РРРР-ММ-ДД`.
String formatIsoDate(DateTime date) => date.toIsoDate();

/// Групує тренування [entries] у відображення за видом активності.
Map<String, List<WorkoutEntry>> groupWorkoutsByActivity(
  Iterable<WorkoutEntry> entries,
) {
  return entries.fold<Map<String, List<WorkoutEntry>>>(
    <String, List<WorkoutEntry>>{},
    (grouped, entry) {
      grouped.putIfAbsent(entry.activity, () => <WorkoutEntry>[]).add(entry);
      return grouped;
    },
  );
}

/// Обчислює агреговані показники для кожної групи з [groupedEntries].
///
/// За замовчуванням групи впорядковуються за спаданням сумарної тривалості.
List<ActivityGroupStats> summarizeActivityGroups(
  Map<String, List<WorkoutEntry>> groupedEntries, {
  bool descending = true,
}) {
  final result = groupedEntries.entries.map((group) {
    final summary = computeWorkoutSummary(group.value);
    return (
      activity: group.key,
      count: summary.count,
      totalDurationMin: summary.totalDurationMin,
      totalDistanceKm: summary.totalDistanceKm,
      averagePulse: summary.averagePulse,
    );
  }).toList();

  result.sort((a, b) {
    final comparison = descending
        ? b.totalDurationMin.compareTo(a.totalDurationMin)
        : a.totalDurationMin.compareTo(b.totalDurationMin);
    return comparison != 0 ? comparison : a.activity.compareTo(b.activity);
  });

  return result;
}

/// Повертає новий список тренувань [entries], відсортований за критерієм [sortBy].
///
/// Підтримує значення [sortByDate] (за датою) та [sortByDuration] (за тривалістю).
/// Напрям сортування задається іменованим параметром [descending].
List<WorkoutEntry> sortWorkouts(
  Iterable<WorkoutEntry> entries, {
  WorkoutSortBy sortBy = WorkoutSortBy.date,
  bool descending = false,
}) {
  final sorted = <WorkoutEntry>[...entries]
    ..sort((a, b) {
      final first = descending ? b : a;
      final second = descending ? a : b;

      switch (sortBy) {
        case WorkoutSortBy.duration:
          final byDuration = first.durationMin.compareTo(second.durationMin);
          return byDuration != 0
              ? byDuration
              : first.date.compareTo(second.date);
        case WorkoutSortBy.date:
          final byDate = first.date.compareTo(second.date);
          return byDate != 0
              ? byDate
              : first.durationMin.compareTo(second.durationMin);
      }
    });

  return sorted;
}

/// Формує підсумковий текстовий звіт за результатами обробки щоденника.
String formatWorkoutReport({
  required List<WorkoutEntry> validEntries,
  required List<String> parseErrors,
  required List<String> validationErrors,
  required ({int total, int valid, int invalid}) validationStats,
  String title = defaultReportTitle,
  int topCount = defaultTopCount,
  bool descending = true,
  WorkoutSortBy sortBy = WorkoutSortBy.duration,
  String separator = defaultColumnSeparator,
  DateTime? referenceDate,
}) {
  final now = referenceDate ?? DateTime.now();
  final summary = computeWorkoutSummary(validEntries);
  final grouped = groupWorkoutsByActivity(validEntries);
  final groupStats = summarizeActivityGroups(grouped, descending: descending);
  final sortedTop = sortWorkouts(
    validEntries,
    sortBy: sortBy,
    descending: descending,
  ).take(topCount);
  final highPulse = filterHighPulseWorkouts(validEntries);
  final longDistance = totalDistanceForLongWorkouts(validEntries);
  final speeds = calculateWorkoutSpeeds(validEntries);

  final buffer = StringBuffer()
    ..writeln(reportDivider)
    ..writeln(title)
    ..writeln(reportDivider)
    ..writeln(
      'Оброблено рядків: ${rawWorkoutRecords.length}$separator'
      'Помилок парсингу: ${parseErrors.length}$separator'
      'Перевірено: ${validationStats.total} '
      '(валідних: ${validationStats.valid}, '
      'з порушеннями: ${validationStats.invalid})',
    );

  if (parseErrors.isNotEmpty) {
    buffer.writeln('\n[Помилки синтаксичного розбору]');
    for (final error in parseErrors) {
      buffer.writeln('  - $error');
    }
  }

  if (validationErrors.isNotEmpty) {
    buffer.writeln('\n[Порушення логічної валідації]');
    for (final error in validationErrors) {
      buffer.writeln('  - $error');
    }
  }

  buffer
    ..writeln('\n[Загальна статистика]')
    ..writeln('  Валідних тренувань: ${summary.count}')
    ..writeln('  Сумарний час: ${summary.totalDurationMin} хв')
    ..writeln(
      '  Сумарна дистанція: ${summary.totalDistanceKm.toStringAsFixed(1)} км',
    )
    ..writeln(
      '  Середній пульс: ${summary.averagePulse.toStringAsFixed(1)} уд/хв',
    )
    ..writeln(
      '  Дистанція тривалих тренувань (>= $defaultLongWorkoutMin хв): '
      '${longDistance.toStringAsFixed(1)} км',
    )
    ..writeln(
      '  Інтенсивних тренувань (пульс >= $defaultHighPulseThreshold уд/хв): '
      '${highPulse.length}',
    );

  final longest = summary.longestWorkout;
  if (longest != null) {
    final ageDays = longest.ageInDays(referenceDate: now);
    buffer.writeln(
      '  Найдовше тренування: ${longest.activity}, ${longest.durationMin} хв '
      '(${formatWorkoutAge(ageDays)})',
    );
  }

  buffer.writeln('\n[Групування за видами активності]');
  for (final group in groupStats) {
    buffer.writeln(
      '  ${group.activity.padRight(_activityColWidth)}$separator'
      '${group.count} тр.$separator'
      '${group.totalDurationMin} хв$separator'
      '${group.totalDistanceKm.toStringAsFixed(1)} км$separator'
      'сер. пульс ${group.averagePulse.toStringAsFixed(1)} уд/хв',
    );
  }

  final orderLabel = descending ? 'за спаданням' : 'за зростанням';
  buffer.writeln(
    '\n[Топ-$topCount тренувань (за ${sortBy.label}, $orderLabel)]',
  );
  for (final entry in sortedTop) {
    final maskedDate = maskDateYear(formatIsoDate(entry.date));
    final ageDays = entry.ageInDays(referenceDate: now);
    buffer.writeln(
      '  $maskedDate$separator'
      '${entry.activity.padRight(_activityColWidth)}$separator'
      '${entry.durationMin.toString().padLeft(3)} хв$separator'
      '${entry.distanceKm.toStringAsFixed(1).padLeft(5)} км$separator'
      '${entry.pulse} уд/хв$separator'
      '${entry.feeling.label.padRight(_feelingColWidth)}$separator'
      '${formatWorkoutAge(ageDays)}',
    );
  }

  if (speeds.isNotEmpty) {
    buffer.writeln('\n[Середня швидкість на дистанційних тренуваннях]');
    for (final item in speeds) {
      buffer.writeln(
        '  ${formatIsoDate(item.date)}$separator'
        '${item.activity.padRight(_activityColWidth)}$separator'
        '${item.speedKmh.toStringAsFixed(1)} км/год',
      );
    }
  }

  buffer.writeln(reportDivider);
  return buffer.toString();
}
