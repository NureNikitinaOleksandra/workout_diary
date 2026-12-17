/// Контракт сутності, яка має унікальний рядковий ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор сутності.
  String get id;
}

/// Узагальнене сховище сутностей, які реалізують інтерфейс [Identifiable].
///
/// Обмеження `T extends Identifiable` гарантує наявність властивості [id]
/// для індексації та пошуку елементів без приведення типів.
class Repository<T extends Identifiable> {
  final Map<String, T> _items = {};

  /// Додає або оновлює елемент [item] у сховищі за його ідентифікатором.
  void add(T item) => _items[item.id] = item;

  /// Додає до сховища всі елементи з послідовності [items].
  void addAll(Iterable<T> items) {
    for (final item in items) {
      add(item);
    }
  }

  /// Повертає елемент за ідентифікатором [id] або `null`, якщо його не знайдено.
  T? findById(String id) => _items[id];

  /// Видаляє елемент за ідентифікатором [id] і повертає `true`, якщо запис існував.
  bool removeById(String id) => _items.remove(id) != null;

  /// Повертає ліниву послідовність елементів, що задовольняють умову [test].
  Iterable<T> where(bool Function(T) test) => _items.values.where(test);

  /// Усі збережені у сховищі елементи.
  Iterable<T> get all => _items.values;

  /// Кількість унікальних елементів у сховищі.
  int get length => _items.length;

  /// Чи є сховище порожнім.
  bool get isEmpty => _items.isEmpty;

  /// Очищає всі записи зі сховища.
  void clear() => _items.clear();
}
