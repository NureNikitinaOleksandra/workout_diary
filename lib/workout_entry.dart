import 'wellbeing.dart';
import 'workout_data.dart'
    show
        csvDelimiter,
        expectedCsvFieldCount,
        maxDistanceKm,
        maxDurationMin,
        maxPulse,
        minDistanceKm,
        minDurationMin,
        minPulse;
import 'workout_parser.dart' show parseDateStrict;

/// Кількість хвилин в одній годині для обчислення середньої швидкості.
const int _minutesPerHour = 60;

/// Незмінна модель запису про фізичне тренування (варіант 7).
class WorkoutEntry {
  /// Дата проведення тренування.
  final DateTime date;

  /// Назва виду активності (наприклад, «Біг», «Плавання», «Силове»).
  final String activity;

  /// Тривалість тренування у хвилинах.
  final int durationMin;

  /// Подолана дистанція в кілометрах.
  final double distanceKm;

  /// Середній пульс за тренування (уд/хв).
  final int pulse;

  /// Оцінка самопочуття після завершення тренування.
  final Wellbeing feeling;

  /// Внутрішній кеш екземплярів для фабричного конструктора [WorkoutEntry.cached].
  static final Map<String, WorkoutEntry> _cache = {};

  /// Створює незмінний запис тренування з перевіркою інваріантів у режимі налагодження.
  const WorkoutEntry({
    required this.date,
    required this.activity,
    required this.durationMin,
    required this.distanceKm,
    required this.pulse,
    required this.feeling,
  }) : assert(activity != '', 'Вид активності не може бути порожнім'),
       assert(
         durationMin >= minDurationMin && durationMin <= maxDurationMin,
         'Тривалість має бути в межах $minDurationMin–$maxDurationMin хв',
       ),
       assert(
         distanceKm >= minDistanceKm && distanceKm <= maxDistanceKm,
         'Дистанція має бути в межах $minDistanceKm–$maxDistanceKm км',
       ),
       assert(
         pulse >= minPulse && pulse <= maxPulse,
         'Пульс має бути в межах $minPulse–$maxPulse уд/хв',
       );

  /// Іменований конструктор для швидкого створення відновлювального тренування.
  WorkoutEntry.recovery({
    required DateTime date,
    required int durationMin,
    required int pulse,
    Wellbeing feeling = Wellbeing.good,
  }) : this(
         date: date,
         activity: 'Відновлення',
         durationMin: durationMin,
         distanceKm: 0.0,
         pulse: pulse,
         feeling: feeling,
       );

  /// Розбирає CSV-подібний рядок [line] у валідний об'єкт [WorkoutEntry].
  ///
  /// Викидає [FormatException], якщо формат рядка або межі полів некоректні.
  factory WorkoutEntry.fromCsv(String line) {
    final parts = line.split(csvDelimiter);
    if (parts.length != expectedCsvFieldCount) {
      throw FormatException(
        'Очікувалося $expectedCsvFieldCount полів, отримано ${parts.length}',
      );
    }

    final rawDate = parts[0].trim();
    final activity = parts[1].trim();
    final rawDuration = parts[2].trim();
    final rawDistance = parts[3].trim();
    final rawPulse = parts[4].trim();
    final rawFeeling = parts[5].trim();

    final date = parseDateStrict(rawDate);
    if (date == null) {
      throw FormatException('Некоректна дата "$rawDate"');
    }

    if (activity.isEmpty) {
      throw const FormatException('Порожній вид активності');
    }

    final durationMin = int.tryParse(rawDuration);
    if (durationMin == null ||
        durationMin < minDurationMin ||
        durationMin > maxDurationMin) {
      throw FormatException('Некоректна тривалість "$rawDuration"');
    }

    final distanceKm = double.tryParse(rawDistance);
    if (distanceKm == null ||
        distanceKm < minDistanceKm ||
        distanceKm > maxDistanceKm) {
      throw FormatException('Некоректна дистанція "$rawDistance"');
    }

    final pulse = int.tryParse(rawPulse);
    if (pulse == null || pulse < minPulse || pulse > maxPulse) {
      throw FormatException('Некоректний пульс "$rawPulse"');
    }

    final feeling = Wellbeing.tryParse(rawFeeling);
    if (feeling == null) {
      throw FormatException('Невідоме самопочуття "$rawFeeling"');
    }

    return WorkoutEntry(
      date: date,
      activity: activity,
      durationMin: durationMin,
      distanceKm: distanceKm,
      pulse: pulse,
      feeling: feeling,
    );
  }

  /// Повертає кешований екземпляр [WorkoutEntry] або створює новий та зберігає його.
  factory WorkoutEntry.cached({
    required DateTime date,
    required String activity,
    required int durationMin,
    required double distanceKm,
    required int pulse,
    required Wellbeing feeling,
  }) {
    final normalizedActivity = activity.trim();
    final key = buildId(
      date: date,
      activity: normalizedActivity,
      durationMin: durationMin,
      pulse: pulse,
    );

    return _cache.putIfAbsent(
      key,
      () => WorkoutEntry(
        date: date,
        activity: normalizedActivity,
        durationMin: durationMin,
        distanceKm: distanceKm,
        pulse: pulse,
        feeling: feeling,
      ),
    );
  }

  /// Формує детермінований ідентифікатор запису за ключовими полями.
  static String buildId({
    required DateTime date,
    required String activity,
    required int durationMin,
    required int pulse,
  }) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-${day}_${activity.trim().toLowerCase()}_'
        '${durationMin}_$pulse';
  }

  /// Поточна кількість унікальних записів у внутрішньому кеші.
  static int get cacheSize => _cache.length;

  /// Очищає внутрішній кеш екземплярів.
  static void clearCache() => _cache.clear();

  /// Унікальний ідентифікатор запису тренування.
  String get id => buildId(
    date: date,
    activity: activity,
    durationMin: durationMin,
    pulse: pulse,
  );

  /// Дата тренування в ISO-форматі `РРРР-ММ-ДД`.
  String get isoDate {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Середня швидкість у км/год (для тренувань без дистанції повертає `0.0`).
  double get speedKmh =>
      distanceKm <= 0 ? 0.0 : distanceKm / (durationMin / _minutesPerHour);

  /// Середній темп у хвилинах на кілометр або `null`, якщо дистанція нульова.
  double? get paceMinPerKm => distanceKm <= 0 ? null : durationMin / distanceKm;

  /// Обчислює вік тренування у повних календарних днях відносно [referenceDate].
  int ageInDays({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final entryDay = DateTime.utc(date.year, date.month, date.day);
    return today.difference(entryDay).inDays;
  }

  @override
  String toString() =>
      'WorkoutEntry($isoDate, $activity, $durationMin хв, '
      '${distanceKm.toStringAsFixed(1)} км, $pulse уд/хв, $feeling)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WorkoutEntry &&
        other.runtimeType == runtimeType &&
        other.date == date &&
        other.activity == activity &&
        other.durationMin == durationMin &&
        other.distanceKm == distanceKm &&
        other.pulse == pulse &&
        other.feeling == feeling;
  }

  @override
  int get hashCode =>
      Object.hash(date, activity, durationMin, distanceKm, pulse, feeling);
}
