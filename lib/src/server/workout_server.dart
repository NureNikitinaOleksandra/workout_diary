import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../models/wellbeing.dart';
import '../models/workout_entry.dart';
import '../storage/json_workout_repository.dart';

/// Типова адреса локального HTTP-сервісу щоденника тренувань.
const String defaultServerHost = 'localhost';

/// Типовий TCP-порт локального HTTP-сервісу.
const int defaultServerPort = 8080;

/// Значення заголовка `content-type` для всіх відповідей сервісу.
const String jsonContentType = 'application/json; charset=utf-8';

/// Формує JSON-відповідь із кодом стану [statusCode] та заголовком UTF-8.
Response _jsonResponse(
  int statusCode,
  Object payload, {
  Map<String, String> extraHeaders = const {},
}) {
  final headers = <String, String>{
    ...extraHeaders,
    HttpHeaders.contentTypeHeader: jsonContentType,
  };
  return Response(
    statusCode,
    body: jsonEncode(payload),
    headers: headers,
    encoding: utf8,
  );
}

/// Формує уніфіковану JSON-відповідь про помилку.
Response _errorResponse(int statusCode, String message) =>
    _jsonResponse(statusCode, {'error': message});

/// Повертає JSON-помилку `404` для невідомих маршрутів.
Response _handleRouteNotFound(Request request) => _errorResponse(
  HttpStatus.notFound,
  'Маршрут "${request.method} /${request.url.path}" не знайдено.',
);

/// Проміжний обробник журналювання HTTP-запитів із методом, шляхом,
/// кодом відповіді та тривалістю обробки.
Middleware requestLoggingMiddleware({void Function(String message)? logger}) {
  final writeLog = logger ?? stdout.writeln;
  return (Handler innerHandler) {
    return (Request request) async {
      final stopwatch = Stopwatch()..start();
      final response = await innerHandler(request);
      stopwatch.stop();

      final timestamp = DateTime.now().toIso8601String();
      final uri = request.requestedUri;
      final target = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
      writeLog(
        '[$timestamp] ${request.method} $target -> '
        '${response.statusCode} (${stopwatch.elapsedMilliseconds} мс)',
      );
      return response;
    };
  };
}

/// Будує [Router] із маршрутами доступу до записів у [repository].
///
/// Підтримує `GET /workouts` (із фільтрами `activity`, `minPulse`, `feeling`),
/// `GET /workouts/<id>` та `POST /workouts`.
Router buildWorkoutRouter(JsonWorkoutRepository repository) {
  final router = Router(notFoundHandler: _handleRouteNotFound);

  router.get('/workouts', (Request request) async {
    final params = request.url.queryParameters;
    final rawActivity = params['activity'];
    final rawMinPulse = params['minPulse'];
    final rawFeeling = params['feeling'];

    int? minPulse;
    if (rawMinPulse != null && rawMinPulse.trim().isNotEmpty) {
      minPulse = int.tryParse(rawMinPulse.trim());
      if (minPulse == null || minPulse <= 0) {
        return _errorResponse(
          HttpStatus.badRequest,
          'Параметр "minPulse" має бути додатним цілим числом.',
        );
      }
    }

    Wellbeing? feeling;
    if (rawFeeling != null && rawFeeling.trim().isNotEmpty) {
      feeling = Wellbeing.tryParse(rawFeeling);
      if (feeling == null) {
        return _errorResponse(
          HttpStatus.badRequest,
          'Невідоме значення параметра "feeling": "$rawFeeling".',
        );
      }
    }

    try {
      final entries = await repository.filter(
        activity: rawActivity,
        minPulse: minPulse,
        feeling: feeling,
      );
      return _jsonResponse(
        HttpStatus.ok,
        entries.map((entry) => entry.toJson()).toList(),
      );
    } on StorageException catch (error) {
      return _errorResponse(HttpStatus.internalServerError, error.message);
    }
  });

  router.get('/workouts/<id>', (Request request, String id) async {
    final String decodedId;
    try {
      decodedId = Uri.decodeComponent(id).trim();
    } on ArgumentError {
      return _errorResponse(
        HttpStatus.badRequest,
        'Некоректне URL-кодування ідентифікатора.',
      );
    }

    if (decodedId.isEmpty) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Ідентифікатор тренування не може бути порожнім.',
      );
    }

    try {
      final entry = await repository.findById(decodedId);
      if (entry == null) {
        return _errorResponse(
          HttpStatus.notFound,
          'Тренування з id "$decodedId" не знайдено.',
        );
      }
      return _jsonResponse(HttpStatus.ok, entry.toJson());
    } on StorageException catch (error) {
      return _errorResponse(HttpStatus.internalServerError, error.message);
    }
  });

  router.post('/workouts', (Request request) async {
    final String rawBody;
    try {
      rawBody = await request.readAsString(utf8);
    } on FormatException catch (error) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Тіло запиту не є коректним UTF-8: ${error.message}',
      );
    }

    if (rawBody.trim().isEmpty) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Тіло POST-запиту не може бути порожнім.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawBody);
    } on FormatException catch (error) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Некоректний синтаксис JSON: ${error.message}',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Очікувався JSON-об’єкт тренування.',
      );
    }

    final WorkoutEntry entry;
    try {
      entry = WorkoutEntry.fromJson(decoded);
    } on FormatException catch (error) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Некоректні дані тренування: ${error.message}',
      );
    } on TypeError catch (error) {
      return _errorResponse(
        HttpStatus.badRequest,
        'Порушено типи полів у JSON: $error',
      );
    }

    try {
      final saved = await repository.upsert(entry);
      return _jsonResponse(
        HttpStatus.created,
        saved.toJson(),
        extraHeaders: {'location': '/workouts/${saved.id}'},
      );
    } on StorageException catch (error) {
      return _errorResponse(HttpStatus.internalServerError, error.message);
    }
  });

  return router;
}

/// Створює готовий [Handler] HTTP-сервісу з конвеєром журналювання.
Handler createWorkoutServerHandler(
  JsonWorkoutRepository repository, {
  bool enableLogging = true,
  void Function(String message)? logger,
}) {
  final router = buildWorkoutRouter(repository);
  var pipeline = const Pipeline();
  if (enableLogging) {
    pipeline = pipeline.addMiddleware(requestLoggingMiddleware(logger: logger));
  }
  return pipeline.addHandler(router.call);
}
