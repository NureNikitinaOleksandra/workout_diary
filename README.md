# Щоденник тренувань (`workout_diary`)

Консольний застосунок на мові Dart (SDK 3.13+) для обліку, валідації, асинхронного збереження, потокової обробки та аналізу записів про фізичні тренування. Проєкт розробляється послідовно в межах циклу лабораторних робіт із дисципліни «Програмування мовою Dart».

## Варіант та предметна область

- **Варіант:** № 7 — **Щоденник тренувань**
- **Основна сутність:** тренування (`WorkoutEntry`)
- **Поля сутності:**
  - `date` (`DateTime`) — дата проведення тренування у форматі `РРРР-ММ-ДД`
  - `activity` (`String`) — вид активності (`Біг`, `Плавання`, `Велоспорт`, `Силове`, `Відновлення` тощо)
  - `durationMin` (`int`) — тривалість тренування у хвилинах
  - `distanceKm` (`double`) — подолана дистанція в кілометрах
  - `pulse` (`int`) — середній пульс (уд/хв)
  - `feeling` (`Wellbeing`) — оцінка самопочуття (`Відмінно`, `Добре`, `Задовільно`, `Втома`)

## Структура проєкту

```text
workout_diary/
├── bin/
│   └── workout_diary.dart           # Точка входу та демонстраційний сценарій (Future, Stream, Isolate)
├── lib/
│   ├── activity_session.dart        # Запечатана ієрархія ActivitySession та домішка HeartRateZoneMixin
│   ├── async_experiments.dart       # Експерименти з «забутим await», Stopwatch, Future.wait, ParallelWaitError та runZonedGuarded
│   ├── async_repository.dart        # Асинхронне сховище AsyncRepository<T Identifiable extends>
│   ├── repository.dart              # Інтерфейс Identifiable та синхронне сховище Repository<T>
│   ├── wellbeing.dart               # Розширене перелічення Wellbeing
│   ├── workout_analytics.dart       # Імпорт CSV, агрегація Record та зіставлення зі зразком
│   ├── workout_data.dart            # Константи предметної області та тестовий набір rawWorkoutRecords
│   ├── workout_entry.dart           # Незмінний клас WorkoutEntry з первинним конструктором
│   ├── workout_extensions.dart      # Методи розширення для DateTime та Iterable<num>
│   ├── workout_isolate_worker.dart  # Важкі обчислення TRIMP в окремому ізоляті через Isolate.run
│   ├── workout_parser.dart          # Безпечний розбір дат із RegExp
│   ├── workout_report.dart          # Форматування консольного звіту та сортування
│   ├── workout_stream_service.dart  # Генератор async*, StreamController, обробка помилок і конвеєр потоку
│   └── workout_validator.dart       # Валідація полів тренування
├── test/
│   └── workout_diary_test.dart      # Модульні тести асинхронного сховища, потоків та ізолятів
├── docs/                            # Звіти до лабораторних робіт у форматі PDF
├── analysis_options.yaml            # Налаштування статичного аналізу (lints + unawaited/discarded_futures)
├── pubspec.yaml                     # Конфігурація пакета та залежностей
└── README.md                        # Документація проєкту
```

## Обґрунтування проєктних рішень та залежностей

- **Розподіл між `bin/` і `lib/`:** у `bin/workout_diary.dart` залишено лише демонстраційний сценарій запуску, усю бізнес-логіку та асинхронні сервіси винесено в `lib/` для повторного використання та ізольованого тестування в `test/workout_diary_test.dart`.
- **Вибір типів даних:** запис із ЛР 1 замінено незмінним класом `WorkoutEntry` із перевизначеними `==` та `hashCode`, категорії самопочуття подано як `enum Wellbeing`, види тренувань — як `sealed class ActivitySession`, а для агрегації використано типізовані `Record` і `Repository<T extends Identifiable>`.
- **Асинхронність, потоки та ізоляти:** для імітації операцій введення-виведення використано `Future.delayed` і узагальнене сховище `AsyncRepository<T extends Identifiable>`; для потокової передачі подій `WorkoutEvent` застосовано ліниві генератори `async*` і `StreamController` з обов’язковим скасуванням `StreamSubscription`; для ресурсомістких обчислень індексу кардіонавантаження використано `Isolate.run` без блокування головного циклу подій.
- **Залежності:** робочий код використовує виключно стандартні бібліотеки Dart (`dart:core`, `dart:async`, `dart:isolate`, `dart:math`). У секції `dev_dependencies` підключено офіційні пакети `lints` (альтернатива — `very_good_analysis` або ручний перелік правил; обрано рекомендований командою Dart набір `package:lints/recommended.yaml` із доповненням `unawaited_futures` і `discarded_futures`) і `test` (альтернатива — власні перевірки через `assert` у `bin/`; обрано стандартний фреймворк `package:test` через підтримку `group`, `setUp` і потокових матчерів `expectLater`); обидва пакети розміщено саме в `dev_dependencies`, оскільки вони потрібні лише під час розробки й перевірки коду та не входять до середовища виконання кінцевого застосунку.

### Обґрунтування `!`, `late` та `dynamic`

- **Оператор `!`** не використовується в `lib/`, `bin/` та `test/`.
- **Тип `dynamic`** не використовується в `lib/`, `bin/` та `test/`.
- **Ключове слово `late`** у виробничому коді (`lib/`, `bin/`) не використовується. Воно застосоване лише в `test/workout_diary_test.dart` для змінних `runEntry`, `strengthEntry`, `swimEntry` (рядки 12–14) і `repository` (рядок 44), які перестворюються перед кожним тестом у відповідних блоках `setUp()`. Це дозволяє залишати змінні ненульовими (non-nullable) без непотрібного перетворення їх на `T?` і використання `!` чи `?.` у кожному `expect(...)`. Ризик `LateInitializationError` під час виконання виключено тим, що `setUp()` гарантовано виконується перед запуском кожного тесту в групі.

## Запуск і перевірка якості

```bash
dart pub get
dart format .
dart analyze
dart fix --dry-run
dart test
dart run
```
