/// Публічний API пакета «Щоденник тренувань» (`workout_diary`).
///
/// Реекспортує моделі предметної області, сховища, аналітику, потокову
/// обробку та утиліти CLI, приховуючи внутрішню реалізацію в `lib/src/`.
library;

export 'src/analytics/workout_analytics.dart';
export 'src/analytics/workout_extensions.dart';
export 'src/analytics/workout_isolate_worker.dart';
export 'src/analytics/workout_stream_service.dart';
export 'src/analytics/workout_validator.dart';
export 'src/cli/workout_cli.dart';
export 'src/cli/workout_report.dart';
export 'src/models/activity_session.dart';
export 'src/models/weather_info.dart';
export 'src/models/wellbeing.dart';
export 'src/models/workout_data.dart' hide WorkoutEntry;
export 'src/models/workout_entry.dart';
export 'src/network/weather_api_client.dart';
export 'src/server/workout_server.dart';
export 'src/storage/async_experiments.dart';
export 'src/storage/async_repository.dart';
export 'src/storage/json_workout_repository.dart';
export 'src/storage/repository.dart';
export 'src/storage/workout_parser.dart';
export 'src/storage/workout_stream_importer.dart';
