import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/weather_info.dart';

/// Типовий тайм-аут одного HTTP-запиту до зовнішнього API.
const Duration defaultRequestTimeout = Duration(seconds: 10);

/// Базовий sealed-клас помилок взаємодії із зовнішнім REST API.
///
/// Розділяє три рівні відмов мережевої взаємодії: транспорт, протокол і дані.
sealed class ApiException implements Exception {
  /// Створює мережевий виняток із описом [message] та опційною першопричиною.
  const ApiException(this.message, {this.cause});

  /// Людинозрозумілий опис помилки.
  final String message;

  /// Початковий виняток, якщо його було перехоплено.
  final Object? cause;
}

/// Рівень 1 (транспорт): немає мережі, DNS не відповів, збій з'єднання або тайм-аут.
final class TransportApiException extends ApiException {
  /// Створює транспортний виняток із ознакою [isTimeout].
  const TransportApiException(
    super.message, {
    this.isTimeout = false,
    super.cause,
  });

  /// Чи виник збій через перевищення ліміту часу очікування відповіді.
  final bool isTimeout;

  @override
  String toString() => isTimeout
      ? 'TransportApiException(timeout): $message'
      : 'TransportApiException: $message';
}

/// Рівень 2 (протокол): сервер відповів HTTP-статусом поза діапазоном `2xx`.
final class ProtocolApiException extends ApiException {
  /// Створює протокольний виняток для HTTP-статусу [statusCode].
  const ProtocolApiException({
    required this.statusCode,
    required String message,
    this.responseBody = '',
  }) : super(message);

  /// Отриманий HTTP-код стану відповіді.
  final int statusCode;

  /// Тіло відповіді сервера для діагностики.
  final String responseBody;

  @override
  String toString() => 'ProtocolApiException($statusCode): $message';
}

/// Рівень 3 (дані): тіло відповіді не є валідним JSON або не відповідає схемі.
final class DataApiException extends ApiException {
  /// Створює виняток некоректних даних відповіді.
  const DataApiException(super.message, {super.cause});

  @override
  String toString() => 'DataApiException: $message';
}

/// HTTP-клієнт для отримання поточної погоди від відкритого сервісу Open-Meteo.
///
/// Приймає [http.Client] через конструктор для повторного використання з'єднань
/// і зручної підміни заглушкою в модульних тестах. Після завершення роботи
/// викликайте [close] у блоці `finally`.
class WeatherApiClient {
  /// Створює клієнт із переданим [http.Client] та лімітом очікування [timeout].
  WeatherApiClient(this._client, {this.timeout = defaultRequestTimeout});

  final http.Client _client;

  /// Максимальний час очікування відповіді на запит.
  final Duration timeout;

  /// Будує URL запиту поточної погоди Open-Meteo через `Uri.https`.
  static Uri buildForecastUri({
    required double latitude,
    required double longitude,
  }) => Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': latitude.toString(),
    'longitude': longitude.toString(),
    'current': 'temperature_2m,precipitation,wind_speed_10m,weather_code',
    'timezone': 'auto',
  });

  /// Запитує поточну погоду для координат ([latitude], [longitude]).
  ///
  /// За потреби [endpointOverride] дозволяє підмінити повний URL запиту
  /// (наприклад, для перевірки сценаріїв збою протоколу або даних).
  ///
  /// Викидає [TransportApiException], [ProtocolApiException] або
  /// [DataApiException] залежно від рівня відмови.
  Future<WeatherInfo> fetchCurrentWeather({
    required double latitude,
    required double longitude,
    Uri? endpointOverride,
  }) async {
    final uri =
        endpointOverride ??
        buildForecastUri(latitude: latitude, longitude: longitude);

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException catch (error) {
      throw TransportApiException(
        'Сервер не відповів за ${timeout.inSeconds} с ($uri).',
        isTimeout: true,
        cause: error,
      );
    } on SocketException catch (error) {
      throw TransportApiException(
        'Немає з\'єднання з сервером: ${error.message}.',
        cause: error,
      );
    } on TlsException catch (error) {
      throw TransportApiException(
        'Помилка TLS-з\'єднання з сервером: ${error.message}.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw TransportApiException(
        'Помилка HTTP-клієнта: ${error.message}.',
        cause: error,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final preview = response.body.length > 160
          ? '${response.body.substring(0, 160)}...'
          : response.body;
      throw ProtocolApiException(
        statusCode: response.statusCode,
        message: 'Сервер повернув код стану ${response.statusCode}.',
        responseBody: preview,
      );
    }

    try {
      final decodedText = utf8.decode(response.bodyBytes);
      final decoded = jsonDecode(decodedText);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Очікувався JSON-об\'єкт у корені відповіді.',
        );
      }
      return WeatherInfo.fromOpenMeteoJson(decoded);
    } on FormatException catch (error) {
      throw DataApiException(
        'Некоректний JSON або формат полів: ${error.message}.',
        cause: error,
      );
    } on TypeError catch (error) {
      throw DataApiException(
        'Невідповідність типів у JSON-відповіді: $error.',
        cause: error,
      );
    }
  }

  /// Закриває внутрішній [http.Client] і вивільняє мережеві ресурси.
  void close() => _client.close();
}
