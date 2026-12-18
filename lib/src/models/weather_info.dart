/// Поточні погодні умови, отримані від зовнішнього REST API Open-Meteo.
class WeatherInfo {
  /// Створює незмінний знімок погоди для заданих координат і часу спостереження.
  const WeatherInfo({
    required this.latitude,
    required this.longitude,
    required this.observedAt,
    required this.temperatureC,
    required this.windSpeedKmh,
    required this.precipitationMm,
    required this.weatherCode,
  });

  /// Географічна широта точки прогнозу.
  final double latitude;

  /// Географічна довгота точки прогнозу.
  final double longitude;

  /// Локальний час спостереження, повернений сервісом Open-Meteo.
  final DateTime observedAt;

  /// Температура повітря (°C) на висоті 2 м.
  final double temperatureC;

  /// Швидкість вітру (км/год) на висоті 10 м.
  final double windSpeedKmh;

  /// Кількість опадів (мм).
  final double precipitationMm;

  /// Погодний код WMO, що описує стан хмарності та опадів.
  final int weatherCode;

  /// Створює [WeatherInfo] із JSON-відповіді Open-Meteo з ручними приведеннями.
  ///
  /// Викидає [TypeError], якщо типи полів не збігаються з очікуваними, або
  /// [FormatException], якщо дата некоректна чи число не є скінченним.
  factory WeatherInfo.fromOpenMeteoJson(Map<String, dynamic> json) {
    final latitude = _readFiniteDouble(json, 'latitude');
    final longitude = _readFiniteDouble(json, 'longitude');
    final current = json['current'] as Map<String, dynamic>;

    final rawTime = current['time'] as String;
    final observedAt = DateTime.tryParse(rawTime);
    if (observedAt == null) {
      throw FormatException('Некоректна дата спостереження "$rawTime".');
    }

    final temperatureC = _readFiniteDouble(current, 'temperature_2m');
    final windSpeedKmh = _readFiniteDouble(current, 'wind_speed_10m');
    final precipitationMm = _readFiniteDouble(current, 'precipitation');
    final rawCode = current['weather_code'] as num;
    if (rawCode.isNaN || rawCode.isInfinite) {
      throw const FormatException('Поле "weather_code" не є скінченним.');
    }

    return WeatherInfo(
      latitude: latitude,
      longitude: longitude,
      observedAt: observedAt,
      temperatureC: temperatureC,
      windSpeedKmh: windSpeedKmh,
      precipitationMm: precipitationMm,
      weatherCode: rawCode.toInt(),
    );
  }

  /// Серіалізує знімок погоди у JSON-сумісний словник.
  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'observedAt': observedAt.toIso8601String(),
    'temperatureC': temperatureC,
    'windSpeedKmh': windSpeedKmh,
    'precipitationMm': precipitationMm,
    'weatherCode': weatherCode,
    'condition': conditionDescription,
    'advice': trainingAdvice,
  };

  /// Текстовий опис погоди за кодом WMO [weatherCode].
  String get conditionDescription => switch (weatherCode) {
    0 => 'Ясно',
    1 || 2 || 3 => 'Мінлива хмарність / похмуро',
    45 || 48 => 'Туман',
    51 || 53 || 55 || 56 || 57 => 'Мряка',
    61 || 63 || 65 || 66 || 67 => 'Дощ',
    71 || 73 || 75 || 77 => 'Сніг',
    80 || 81 || 82 => 'Злива',
    85 || 86 => 'Снігопад',
    95 || 96 || 99 => 'Гроза',
    _ => 'Невизначені опади (код $weatherCode)',
  };

  /// Практична рекомендація щодо тренування просто неба.
  String get trainingAdvice {
    if (weatherCode >= 95) {
      return 'Гроза: краще перенести тренування в зал.';
    }
    if (precipitationMm >= 2.0) {
      return 'Відчутні опади: радимо заняття в приміщенні або непромокальний верх.';
    }
    if (temperatureC < -10.0) {
      return 'Сильний мороз: скоротіть інтенсивність або оберіть зал.';
    }
    if (temperatureC > 28.0) {
      return 'Спека: тренуйтеся вранці чи ввечері та візьміть воду.';
    }
    if (windSpeedKmh > 35.0) {
      return 'Сильний вітер: плануйте захищений маршрут для бігу чи велосипеда.';
    }
    return 'Сприятливі умови для тренування надворі.';
  }

  static double _readFiniteDouble(Map<String, dynamic> map, String key) {
    final value = (map[key] as num).toDouble();
    if (value.isNaN || value.isInfinite) {
      throw FormatException('Поле "$key" має бути скінченним числом.');
    }
    return value;
  }

  @override
  String toString() =>
      'WeatherInfo(${temperatureC.toStringAsFixed(1)} °C, '
      'вітер ${windSpeedKmh.toStringAsFixed(1)} км/год, '
      'опади ${precipitationMm.toStringAsFixed(1)} мм, $conditionDescription)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WeatherInfo &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.observedAt == observedAt &&
        other.temperatureC == temperatureC &&
        other.windSpeedKmh == windSpeedKmh &&
        other.precipitationMm == precipitationMm &&
        other.weatherCode == weatherCode;
  }

  @override
  int get hashCode => Object.hash(
    latitude,
    longitude,
    observedAt,
    temperatureC,
    windSpeedKmh,
    precipitationMm,
    weatherCode,
  );
}
