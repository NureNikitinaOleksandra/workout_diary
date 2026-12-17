/// Утилітні методи форматування та календарної арифметики для [DateTime].
extension DateFormattingExtension on DateTime {
  /// Повертає дату у форматі `РРРР-ММ-ДД`.
  String toIsoDate() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Повертає кількість повних календарних днів від поточної дати до [other].
  ///
  /// Обчислення виконується в UTC, щоб уникнути похибки через перехід
  /// на літній чи зимовий час.
  int calendarDaysUntil(DateTime other) {
    final startUtc = DateTime.utc(year, month, day);
    final endUtc = DateTime.utc(other.year, other.month, other.day);
    return endUtc.difference(startUtc).inDays;
  }
}

/// Додаткові статистичні методи для числових послідовностей [Iterable].
extension NumericIterableExtension on Iterable<num> {
  /// Обчислює середнє арифметичне елементів або повертає `0.0`,
  /// якщо послідовність порожня.
  double averageOrZero() {
    var count = 0;
    var sum = 0.0;
    for (final value in this) {
      sum += value.toDouble();
      count++;
    }
    return count == 0 ? 0.0 : sum / count;
  }
}
