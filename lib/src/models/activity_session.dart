import '../analytics/workout_extensions.dart';
import 'wellbeing.dart';
import 'workout_entry.dart';

/// Масштабуючий дільник пульсу у спрощеній формулі енерговитрат.
const double _caloriesPulseDivisor = 20.0;

/// Коефіцієнт енерговитрат для кардіотренувань.
const double _cardioMetFactor = 1.25;

/// Коефіцієнт енерговитрат для силових тренувань.
const double _strengthMetFactor = 1.05;

/// Коефіцієнт енерговитрат для відновлювальних занять.
const double _recoveryMetFactor = 0.65;

/// Додаткові витрати калорій за кожен кілометр дистанції у кардіо.
const double _caloriesPerKmBonus = 18.0;

/// Додаткові витрати калорій за кожен робочий підхід у силовому тренуванні.
const double _caloriesPerSetBonus = 6.5;

/// Кількість робочих підходів у силовому тренуванні за замовчуванням.
const int _defaultStrengthSets = 12;

/// Поріг високого пульсу (уд/хв) для анаеробної/високоінтенсивної зони.
const int _highPulseThreshold = 155;

/// Поріг середнього пульсу (уд/хв) для аеробної зони.
const int _aerobicPulseThreshold = 135;

/// Рекомендований час відновлення після інтенсивного навантаження (год).
const int _longRestHours = 36;

/// Рекомендований час відновлення після помірного навантаження (год).
const int _standardRestHours = 24;

/// Рекомендований час відновлення після легкого заняття (год).
const int _lightRestHours = 12;

/// Контракт сутностей тренування, що мають виміряний пульс (уд/хв).
abstract interface class PulseTrackable {
  /// Середній пульс за тренування (уд/хв).
  int get pulse;
}

/// Домішка з розрахунком кардіо-зон та інтенсивності тренування.
///
/// Обмеження `on PulseTrackable` звужує коло класів, до яких її можна
/// підмішати, та відкриває прямий доступ до властивості [pulse].
mixin HeartRateZoneMixin on PulseTrackable {
  /// Назва пульсової зони на основі середнього пульсу за сесію.
  String get heartRateZone {
    if (pulse >= _highPulseThreshold) {
      return 'Висока (анаеробна)';
    }
    if (pulse >= _aerobicPulseThreshold) {
      return 'Аеробна';
    }
    return 'Помірна';
  }

  /// Чи є тренування високоінтенсивним за пульсовим порогом.
  bool get isHighIntensity => pulse >= _highPulseThreshold;
}

/// Запечатаний базовий тип тренувальної сесії для поліморфної обробки.
sealed class ActivitySession({
  required final DateTime date,
  required final int durationMin,
  @override required final int pulse,
  required final Wellbeing feeling,
}) implements PulseTrackable {
  this
    : assert(durationMin > 0, 'Тривалість сесії має бути додатною'),
      assert(pulse > 0, 'Пульс сесії має бути додатним');

  /// Створює спеціалізований підтип [ActivitySession] із запису [entry].
  factory ActivitySession.fromEntry(WorkoutEntry entry) {
    final normalized = entry.activity.trim().toLowerCase();
    return switch (normalized) {
      'біг' || 'велоспорт' || 'плавання' => CardioSession(
        date: entry.date,
        durationMin: entry.durationMin,
        pulse: entry.pulse,
        feeling: entry.feeling,
        kind: entry.activity,
        distanceKm: entry.distanceKm,
      ),
      'силове' => StrengthSession(
        date: entry.date,
        durationMin: entry.durationMin,
        pulse: entry.pulse,
        feeling: entry.feeling,
      ),
      _ => RecoverySession(
        date: entry.date,
        durationMin: entry.durationMin,
        pulse: entry.pulse,
        feeling: entry.feeling,
        focus: entry.activity,
      ),
    };
  }

  /// Короткий заголовок категорії тренування.
  String get categoryTitle;

  /// Поліморфна оцінка витрачених калорій (ккал) для конкретного типу сесії.
  double estimateCalories();
}

/// Кардіотренування з урахуванням виду активності та дистанції.
final class CardioSession({
  required super.date,
  required super.durationMin,
  required super.pulse,
  required super.feeling,
  required final String kind,
  required final double distanceKm,
}) extends ActivitySession with HeartRateZoneMixin {
  @override
  String get categoryTitle => 'Кардіо ($kind)';

  @override
  double estimateCalories() =>
      durationMin * (pulse / _caloriesPulseDivisor) * _cardioMetFactor +
      distanceKm * _caloriesPerKmBonus;

  @override
  String toString() =>
      'CardioSession(${date.toIsoDate()}, $kind, '
      '${distanceKm.toStringAsFixed(1)} км, $durationMin хв, '
      '$pulse уд/хв, зона: $heartRateZone)';
}

/// Силове тренування з кількістю робочих підходів та цільовою групою.
final class StrengthSession({
  required super.date,
  required super.durationMin,
  required super.pulse,
  required super.feeling,
  final String focusArea = 'Базове',
  final int workingSets = _defaultStrengthSets,
}) extends ActivitySession with HeartRateZoneMixin {
  @override
  String get categoryTitle => 'Силове ($focusArea)';

  @override
  double estimateCalories() =>
      durationMin * (pulse / _caloriesPulseDivisor) * _strengthMetFactor +
      workingSets * _caloriesPerSetBonus;

  @override
  String toString() =>
      'StrengthSession(${date.toIsoDate()}, $focusArea, '
      '$workingSets підх., $durationMin хв, $pulse уд/хв, зона: $heartRateZone)';
}

/// Відновлювальне заняття низької інтенсивності без пульсових зон навантаження.
final class RecoverySession({
  required super.date,
  required super.durationMin,
  required super.pulse,
  required super.feeling,
  final String focus = 'Мобільність та розтяжка',
}) extends ActivitySession {
  @override
  String get categoryTitle => 'Відновлення ($focus)';

  @override
  double estimateCalories() =>
      durationMin * (pulse / _caloriesPulseDivisor) * _recoveryMetFactor;

  @override
  String toString() =>
      'RecoverySession(${date.toIsoDate()}, $focus, '
      '$durationMin хв, $pulse уд/хв)';
}

/// Обчислює рекомендований час відновлення (у годинах) за типом сесії.
///
/// Використовує вичерпний `switch`-вираз без гілки `default`.
int recommendedRestHours(ActivitySession session) => switch (session) {
  CardioSession(:final pulse) =>
    pulse >= _highPulseThreshold ? _longRestHours : _standardRestHours,
  StrengthSession() => _longRestHours,
  RecoverySession() => _lightRestHours,
};
