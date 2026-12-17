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
export 'src/cli/workout_report.dart';
export 'src/models/activity_session.dart';
export 'src/models/wellbeing.dart';
export 'src/models/workout_data.dart' hide WorkoutEntry;
export 'src/models/workout_entry.dart';
export 'src/storage/async_experiments.dart';
export 'src/storage/async_repository.dart';
export 'src/storage/repository.dart';
export 'src/storage/workout_parser.dart';
