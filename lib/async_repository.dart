import 'repository.dart';

/// Стандартна затримка для імітації асинхронної операції введення-виведення.
const Duration defaultIoDelay = Duration(milliseconds: 200);

/// Тривалість одного кроку (мс) у тесті послідовного й одночасного запуску.
const Duration benchmarkStepDelay = Duration(milliseconds: 500);

/// Виняток шару асинхронного доступу до даних сховища.
final class RepositoryException implements Exception {
  /// Створює виняток із людинозрозумілим описом [message].
  const RepositoryException(this.message);

  /// Текстовий опис причини збою.
  final String message;

  @override
  String toString() => 'RepositoryException: $message';
}

/// Асинхронне сховище сутностей предметної області, що реалізують [Identifiable].
///
/// Імітує затримки дискового або мережевого обміну через [Future.delayed].
class AsyncRepository<T extends Identifiable> {
  /// Створює асинхронне сховище із заданою затримкою операцій [ioDelay]
  /// та необов'язковим початковим набором сутностей [initialItems].
  AsyncRepository({
    this.ioDelay = defaultIoDelay,
    Iterable<T> initialItems = const [],
  }) {
    for (final item in initialItems) {
      _items[item.id] = item;
    }
  }

  /// Імітована тривалість однієї асинхронної операції.
  final Duration ioDelay;

  final Map<String, T> _items = {};

  /// Асинхронно завантажує сутність за ідентифікатором [id]
  /// або повертає `null`, якщо запис відсутній.
  Future<T?> load(String id) async {
    await Future<void>.delayed(ioDelay);
    return _items[id];
  }

  /// Асинхронно завантажує незмінний список усіх збережених сутностей.
  Future<List<T>> loadAll() async {
    await Future<void>.delayed(ioDelay);
    return List<T>.unmodifiable(_items.values);
  }

  /// Асинхронно зберігає або оновлює сутність [item] у сховищі.
  ///
  /// Якщо [simulateError] має значення `true`, після затримки викидає
  /// виняток [RepositoryException].
  Future<T> save(T item, {bool simulateError = false}) async {
    await Future<void>.delayed(ioDelay);
    if (simulateError) {
      throw RepositoryException('Помилка збереження запису "${item.id}"');
    }
    _items[item.id] = item;
    return item;
  }

  /// Асинхронно видаляє сутність за ідентифікатором [id].
  ///
  /// Повертає `true`, якщо запис існував і був вилучений, або `false` інакше.
  Future<bool> delete(String id) async {
    await Future<void>.delayed(ioDelay);
    return _items.remove(id) != null;
  }

  /// Поточна кількість записів у внутрішньому буфері сховища.
  int get count => _items.length;
}
