/// Оцінка самопочуття спортсмена після тренування.
enum Wellbeing {
  excellent('Відмінно', 4),
  good('Добре', 3),
  satisfactory('Задовільно', 2),
  fatigue('Втома', 1);

  /// Створює елемент перелічення з українською назвою [label]
  /// та числовим балом відновлення [recoveryScore].
  const Wellbeing(this.label, this.recoveryScore);

  /// Локалізована текстова назва стану самопочуття.
  final String label;

  /// Числова оцінка рівня відновлення (від 1 до 4).
  final int recoveryScore;

  /// Повертає рекомендацію щодо наступного тренування на основі стану.
  String loadAdvice() => switch (this) {
    Wellbeing.excellent => 'Можна планувати інтервальне або інтенсивне заняття',
    Wellbeing.good => 'Оптимальний стан для стандартного тренування',
    Wellbeing.satisfactory => 'Бажано помірне навантаження без рекордів',
    Wellbeing.fatigue => 'Рекомендовано день відпочинку або легке відновлення',
  };

  /// Повертає елемент [Wellbeing] за рядковою міткою [raw] або `null`,
  /// якщо значення не відповідає жодному допустимому стану.
  static Wellbeing? tryParse(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in Wellbeing.values) {
      if (value.label.toLowerCase() == normalized ||
          value.name.toLowerCase() == normalized) {
        return value;
      }
    }
    return null;
  }

  @override
  String toString() => label;
}
