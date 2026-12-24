import '../domain/entities.dart';

/// Default categories in the user's language. They are ordinary records that
/// the user can rename, so they are data and not part of the ARB files.
List<Category> defaultCategories(String languageCode) {
  final uk = languageCode == 'uk';
  var order = 0;
  return [
    for (final (id, parent, icon, color, en, ukrainian) in _expenses)
      Category(
        id: id,
        parentId: parent,
        name: uk ? ukrainian : en,
        kind: CategoryKind.expense,
        icon: icon,
        color: color,
        sortOrder: order++,
      ),
    for (final (id, icon, color, en, ukrainian) in _income)
      Category(
        id: id,
        name: uk ? ukrainian : en,
        kind: CategoryKind.income,
        icon: icon,
        color: color,
        sortOrder: order++,
      ),
  ];
}

const _expenses = [
  ('food', null, 'food', 0, 'Food', 'Їжа'),
  ('groceries', 'food', 'basket', 0, 'Groceries', 'Продукти'),
  ('cafes', 'food', 'coffee', 0, 'Cafés and restaurants', 'Кафе та ресторани'),
  ('home', null, 'home', 1, 'Home', 'Дім'),
  ('rent', 'home', 'key', 1, 'Rent', 'Оренда'),
  ('utilities', 'home', 'bolt', 1, 'Utilities', 'Комунальні послуги'),
  ('internet', 'home', 'wifi', 1, 'Phone and internet', 'Зв’язок та інтернет'),
  ('transport', null, 'bus', 2, 'Transport', 'Транспорт'),
  ('fuel', 'transport', 'fuel', 2, 'Fuel', 'Пальне'),
  ('taxi', 'transport', 'car', 2, 'Taxi', 'Таксі'),
  ('health', null, 'health', 3, 'Health', 'Здоров’я'),
  ('clothes', null, 'clothes', 4, 'Clothes', 'Одяг'),
  ('fun', null, 'fun', 5, 'Leisure', 'Дозвілля'),
  ('subscriptions', 'fun', 'repeat', 5, 'Subscriptions', 'Підписки'),
  ('travel', null, 'plane', 6, 'Travel', 'Подорожі'),
  ('gifts', null, 'gift', 7, 'Gifts', 'Подарунки'),
  ('education', null, 'book', 8, 'Education', 'Освіта'),
  ('other', null, 'tag', 9, 'Other', 'Інше'),
];

const _income = [
  ('salary', 'work', 2, 'Salary', 'Зарплата'),
  ('freelance', 'laptop', 6, 'Freelance', 'Фриланс'),
  ('interest', 'savings', 8, 'Interest', 'Відсотки'),
  ('other_income', 'tag', 9, 'Other income', 'Інші доходи'),
];
