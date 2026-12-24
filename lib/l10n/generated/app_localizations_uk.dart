// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appName => 'Pennyleaf';

  @override
  String get cancel => 'Скасувати';

  @override
  String get save => 'Зберегти';

  @override
  String get delete => 'Видалити';

  @override
  String get undo => 'Повернути';

  @override
  String get edit => 'Змінити';

  @override
  String get retry => 'Спробувати ще раз';

  @override
  String get continueAction => 'Продовжити';

  @override
  String get discard => 'Відкинути';

  @override
  String get seeAll => 'Усі';

  @override
  String get add => 'Додати';

  @override
  String get amountHidden => 'Суму приховано';

  @override
  String get loading => 'Завантаження';

  @override
  String get lockTitle => 'Pennyleaf заблоковано';

  @override
  String get lockReason => 'Розблокуйте Pennyleaf';

  @override
  String get unlock => 'Розблокувати';

  @override
  String get lockCancelled =>
      'Розблокування скасовано. Натисніть «Розблокувати», щоб спробувати ще раз.';

  @override
  String get lockLockedOut =>
      'Забагато спроб. Зачекайте трохи або скористайтеся PIN-кодом, ключем чи паролем.';

  @override
  String get lockNoCredentials =>
      'На пристрої немає блокування екрана. Увімкніть його в налаштуваннях системи й поверніться.';

  @override
  String get lockUnavailable =>
      'Пристрій не зміг підтвердити вашу особу. Перезавантажте його та спробуйте ще раз.';

  @override
  String get problemZeroAmount => 'Введіть суму, відмінну від нуля.';

  @override
  String get problemAmountTooLarge => 'Ця сума завелика. Введіть меншу.';

  @override
  String get problemSameAccount => 'Виберіть два різні рахунки.';

  @override
  String get problemMissingReceiver => 'Виберіть рахунок отримання та суму.';

  @override
  String get problemTransferAmounts => 'Перевірте обидві суми переказу.';

  @override
  String get problemSplitMismatch =>
      'Частини не дорівнюють загальній сумі. Змініть їх або суму.';

  @override
  String get problemMissingCategory => 'Виберіть категорію.';

  @override
  String get problemTextTooLong =>
      'Текст задовгий. Скоротіть отримувача, нотатку або мітки.';

  @override
  String get failureInvalidName => 'Введіть назву до 80 символів.';

  @override
  String failureCurrencyLocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Валюту не можна змінити: на рахунку є $count запису. Створіть новий рахунок.',
      many:
          'Валюту не можна змінити: на рахунку є $count записів. Створіть новий рахунок.',
      few:
          'Валюту не можна змінити: на рахунку є $count записи. Створіть новий рахунок.',
      one:
          'Валюту не можна змінити: на рахунку є $count запис. Створіть новий рахунок.',
    );
    return '$_temp0';
  }

  @override
  String get failureDifferentCurrencies =>
      'Тут різні валюти. Виберіть варіант із такою самою валютою.';

  @override
  String failureCategoryInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Цю категорію використовують $count запису. Об’єднайте її з іншою.',
      many:
          'Цю категорію використовують $count записів. Об’єднайте її з іншою.',
      few: 'Цю категорію використовують $count записи. Об’єднайте її з іншою.',
      one: 'Цю категорію використовує $count запис. Об’єднайте її з іншою.',
    );
    return '$_temp0';
  }

  @override
  String get failureCategoryLevel =>
      'Категорії мають лише два рівні. Спершу перемістіть або об’єднайте підкатегорії.';

  @override
  String get failureBudgetExists =>
      'Ця категорія вже має бюджет. Змініть його.';

  @override
  String get failureTotalTooLarge =>
      'Загальна сума була б завеликою для точного обліку. Перевірте суму.';

  @override
  String get failureNotFound =>
      'Цього запису вже немає. Поверніться до списку.';

  @override
  String get failureStorageFull =>
      'На пристрої немає місця, тому нічого не збережено. Звільніть місце та спробуйте ще раз.';

  @override
  String get failureBackupUnreadable =>
      'Це не резервна копія Pennyleaf, або файл пошкоджено. Ваші дані не змінено. Виберіть інший файл.';

  @override
  String get failureBackupPassword =>
      'Неправильний пароль або файл змінено. Ваші дані не змінено. Перевірте пароль і спробуйте ще раз.';

  @override
  String get failureBackupTooNew =>
      'Цю копію створила новіша версія Pennyleaf. Оновіть застосунок і відновіть дані.';

  @override
  String get failureFileUnreadable =>
      'Файл порожній або не є таблицею. Виберіть файл CSV.';

  @override
  String get failureCancelled => 'Скасовано. Нічого не збережено.';

  @override
  String get failureUnexpected =>
      'Сталася помилка, нічого не збережено. Спробуйте ще раз.';

  @override
  String get welcomeTitle => 'Знайте, куди йдуть гроші';

  @override
  String get welcomeText =>
      'Усе зберігається на цьому пристрої в зашифрованому вигляді. Обліковий запис не потрібен.';

  @override
  String get welcomeCurrency => 'Ваша основна валюта';

  @override
  String get welcomeStart => 'Почати';

  @override
  String get welcomeSample => 'Переглянути на прикладі';

  @override
  String get welcomeRestore => 'Відновити резервну копію';

  @override
  String get sampleBanner =>
      'Ви переглядаєте приклад даних. Щодня він починається спочатку.';

  @override
  String get sampleLeave => 'До моїх даних';

  @override
  String get demoBanner =>
      'Вебдемо з прикладом даних. Блокування, нагадування та синхронізація працюють лише в телефоні.';

  @override
  String get recoveryTitle => 'Дані не вдалося відкрити';

  @override
  String get recoveryKeyLost =>
      'На пристрої немає ключа, який захищає ваші дані. Так буває після скидання системи. Файли на місці, але без ключа їх не прочитати.';

  @override
  String get recoveryUnreadable =>
      'Файл даних пошкоджено або його не вдається прочитати. Іноді допомагає перезавантаження пристрою.';

  @override
  String get recoveryRestore => 'Відновити з копії';

  @override
  String get recoveryFresh => 'Почати з порожнього';

  @override
  String get recoveryFreshTitle => 'Почати спочатку?';

  @override
  String get recoveryFreshText =>
      'Застосунок почне з чистого аркуша. Непрочитані файли залишаться на пристрої, але застосунок їх не використовуватиме.';

  @override
  String get recoveryFreshAction => 'Почати спочатку';

  @override
  String get navHome => 'Огляд';

  @override
  String get navTransactions => 'Записи';

  @override
  String get navPlan => 'План';

  @override
  String get navReports => 'Звіти';

  @override
  String get settings => 'Налаштування';

  @override
  String get hideAmounts => 'Приховати суми';

  @override
  String get showAmounts => 'Показати суми';

  @override
  String get addTransaction => 'Додати запис';

  @override
  String get currencySearch => 'Пошук валюти';

  @override
  String get restoreRunning => 'Відновлення…';

  @override
  String get restoreDone => 'Дані відновлено.';

  @override
  String get password => 'Пароль';

  @override
  String get passwordRepeat => 'Повторіть пароль';

  @override
  String get passwordTitle => 'Пароль цієї копії';

  @override
  String get passwordNewTitle => 'Захистіть копію';

  @override
  String get passwordWarning =>
      'Без цього пароля ніхто не відкриє копію, навіть ви. Скинути його неможливо.';

  @override
  String get passwordEmpty => 'Введіть пароль.';

  @override
  String get passwordTooShort => 'Використайте щонайменше 8 символів.';

  @override
  String get passwordMismatch => 'Паролі не збігаються.';

  @override
  String get passwordShow => 'Показати пароль';

  @override
  String get passwordHide => 'Приховати пароль';

  @override
  String get exportSave => 'Зберегти у файл';

  @override
  String get exportShare => 'Поділитися';

  @override
  String get exportRunning => 'Готуємо файл…';

  @override
  String exportSaved(String name) {
    return 'Збережено $name';
  }

  @override
  String get exportFailed =>
      'Не вдалося записати файл. Виберіть інше місце та спробуйте ще раз.';

  @override
  String get backupTitle => 'Резервна копія';

  @override
  String get backupText =>
      'Копія — це один зашифрований файл з усіма даними. Зберігайте його не лише на цьому телефоні.';

  @override
  String get backupCreate => 'Створити копію';

  @override
  String get restoreText =>
      'Відновлення замінить усі дані в застосунку вмістом файлу.';

  @override
  String get restoreAction => 'Відновити';

  @override
  String get restoreConfirmTitle => 'Замінити всі поточні дані?';

  @override
  String get restoreConfirmText =>
      'Усі поточні дані буде замінено копією. Якщо вони можуть знадобитися, спершу створіть їхню копію.';

  @override
  String get today => 'Сьогодні';

  @override
  String get yesterday => 'Учора';

  @override
  String get done => 'Готово';

  @override
  String get remove => 'Прибрати';

  @override
  String get less => 'Менше';

  @override
  String get more => 'Більше';

  @override
  String get paste => 'Вставити';

  @override
  String get date => 'Дата';

  @override
  String get amount => 'Сума';

  @override
  String get amountSent => 'Ви надсилаєте';

  @override
  String get amountReceived => 'Надходить';

  @override
  String get amountInvalid => 'Це не сума';

  @override
  String get amountDivisionByZero => 'На нуль ділити не можна';

  @override
  String get pasteFailed => 'Скопійований текст не є сумою.';

  @override
  String get keySeparator => 'Десятковий розділювач';

  @override
  String get keyBackspace => 'Стерти останню цифру. Утримуйте, щоб очистити.';

  @override
  String get keyDivide => 'Поділити';

  @override
  String get keyMultiply => 'Помножити';

  @override
  String get keyMinus => 'Мінус';

  @override
  String get keyPlus => 'Плюс';

  @override
  String get kindExpense => 'Витрата';

  @override
  String get kindIncome => 'Дохід';

  @override
  String get kindTransfer => 'Переказ';

  @override
  String get kindAdjustment => 'Коригування балансу';

  @override
  String get account => 'Рахунок';

  @override
  String get fromAccount => 'З рахунку';

  @override
  String get toAccount => 'На рахунок';

  @override
  String get chooseAccount => 'Виберіть рахунок';

  @override
  String get chooseReceiver => 'Куди?';

  @override
  String get swapAccounts => 'Поміняти рахунки місцями';

  @override
  String get category => 'Категорія';

  @override
  String get chooseCategory => 'Виберіть';

  @override
  String get split => 'Розділити';

  @override
  String get splitTitle => 'Розподіл за категоріями';

  @override
  String get splitNeedsAmount => 'Спершу введіть загальну суму.';

  @override
  String splitTotal(String amount) {
    return 'Разом: $amount';
  }

  @override
  String get splitAdd => 'Додати частину';

  @override
  String get splitRemove => 'Прибрати частину';

  @override
  String get splitFillRest => 'Додати решту сюди';

  @override
  String splitRest(String amount) {
    return 'Залишилося розподілити: $amount';
  }

  @override
  String get splitComplete => 'Частини відповідають загальній сумі.';

  @override
  String get payee => 'Отримувач';

  @override
  String get note => 'Нотатка';

  @override
  String get tags => 'Мітки';

  @override
  String get tagsHint => 'Розділяйте комами';

  @override
  String get refund => 'Повернення коштів';

  @override
  String get refundHint => 'Гроші повернулися, тож витрати зменшаться.';

  @override
  String get incomeReturned => 'Повернений дохід';

  @override
  String get incomeReturnedHint => 'Ви повернули кошти, тож дохід зменшиться.';

  @override
  String get editTransaction => 'Змінити запис';

  @override
  String get transactionDeleted => 'Запис видалено';

  @override
  String get duplicate => 'Дублювати';

  @override
  String get discardTitle => 'Відкинути зміни?';

  @override
  String get discardText => 'Введені дані буде втрачено.';

  @override
  String get draftRestored => 'Незбережений запис відновлено.';

  @override
  String get notFoundTitle => 'Тут нічого немає';

  @override
  String get repeat => 'Повторювати';

  @override
  String get daily => 'Щодня';

  @override
  String get weekly => 'Щотижня';

  @override
  String get monthly => 'Щомісяця';

  @override
  String get yearly => 'Щороку';

  @override
  String everyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Кожні $count дня',
      many: 'Кожні $count днів',
      few: 'Кожні $count дні',
      one: 'Кожен $count день',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Кожні $count тижня',
      many: 'Кожні $count тижнів',
      few: 'Кожні $count тижні',
      one: 'Кожен $count тиждень',
    );
    return '$_temp0';
  }

  @override
  String everyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Кожні $count місяця',
      many: 'Кожні $count місяців',
      few: 'Кожні $count місяці',
      one: 'Кожен $count місяць',
    );
    return '$_temp0';
  }

  @override
  String everyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Кожні $count року',
      many: 'Кожні $count років',
      few: 'Кожні $count роки',
      one: 'Кожен $count рік',
    );
    return '$_temp0';
  }

  @override
  String get endNever => 'Без кінця';

  @override
  String get endOnDate => 'До дати';

  @override
  String endUntil(String date) {
    return 'До $date';
  }

  @override
  String get endAfterCount => 'Кілька разів';

  @override
  String times(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count разу',
      many: '$count разів',
      few: '$count рази',
      one: '$count раз',
    );
    return '$_temp0';
  }

  @override
  String get ruleAutomatic => 'Додавати автоматично';

  @override
  String get ruleAutomaticOn => 'Записи з’являтимуться у свою дату.';

  @override
  String get ruleAutomaticOff => 'Спершу ви підтверджуєте кожен запис.';

  @override
  String get ruleNew => 'Новий регулярний запис';

  @override
  String get ruleEdit => 'Змінити регулярний запис';

  @override
  String splitInto(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count категорії',
      many: '$count категорій',
      few: '$count категорії',
      one: '$count категорія',
    );
    return '$_temp0';
  }

  @override
  String accountDeletedName(String name) {
    return '$name (видалено)';
  }

  @override
  String get searchHint => 'Пошук: отримувач, нотатка, мітка';

  @override
  String get filters => 'Фільтри';

  @override
  String get filtersActive => 'Фільтри, увімкнено';

  @override
  String get filtersClear => 'Очистити';

  @override
  String get filtersApply => 'Показати';

  @override
  String get clear => 'Очистити';

  @override
  String get any => 'Будь-що';

  @override
  String get dateRange => 'Дати';

  @override
  String get amountFrom => 'Сума від';

  @override
  String get amountTo => 'Сума до';

  @override
  String get transactionsEmptyTitle => 'Записів ще немає';

  @override
  String get transactionsEmptyText =>
      'Додайте першу витрату. Це займе кілька секунд.';

  @override
  String get searchEmptyTitle => 'Нічого не знайдено';

  @override
  String get searchEmptyText => 'Спробуйте інші слова або менше фільтрів.';

  @override
  String get loadFailedTitle => 'Не вдалося завантажити';

  @override
  String get loadFailedText =>
      'Ваші дані в безпеці. Поверніться та відкрийте екран ще раз.';

  @override
  String get totalBalance => 'Загальний баланс';

  @override
  String addRateForTotal(String currency) {
    return 'Додайте курси, щоб бачити одну суму в $currency';
  }

  @override
  String get spending => 'Витрати';

  @override
  String get income => 'Доходи';

  @override
  String get recent => 'Останні';

  @override
  String get draftWaiting => 'Є незбережений запис.';

  @override
  String get waitingTitle => 'Чекають на вас';

  @override
  String get accounts => 'Рахунки';

  @override
  String get accountAdd => 'Додати рахунок';

  @override
  String get accountEdit => 'Змінити рахунок';

  @override
  String get accountsEmptyTitle => 'Де ваші гроші?';

  @override
  String get accountsEmptyText =>
      'Додайте перший рахунок: картку, готівку або заощадження.';

  @override
  String get accountCash => 'Готівка';

  @override
  String get accountCard => 'Картка';

  @override
  String get accountSavings => 'Заощадження';

  @override
  String get accountCredit => 'Кредит';

  @override
  String get accountNoEntries => 'На цьому рахунку ще немає записів.';

  @override
  String get reorder => 'Перетягніть, щоб змінити порядок';

  @override
  String get archive => 'Архівувати';

  @override
  String get unarchive => 'Повернути з архіву';

  @override
  String get archived => 'В архіві';

  @override
  String get adjustBalance => 'Виправити баланс';

  @override
  String get adjustBalanceText =>
      'Введіть, скільки там насправді. Різницю буде додано окремим записом.';

  @override
  String get adjustBalanceField => 'Фактичний баланс';

  @override
  String accountDeleteTitle(String name) {
    return 'Видалити «$name»?';
  }

  @override
  String get accountDeleteEmpty => 'На цьому рахунку немає записів.';

  @override
  String accountDeleteText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'На ньому $count запису. Що з ними зробити?',
      many: 'На ньому $count записів. Що з ними зробити?',
      few: 'На ньому $count записи. Що з ними зробити?',
      one: 'На ньому $count запис. Що з ним зробити?',
    );
    return '$_temp0';
  }

  @override
  String get accountDeleteMove => 'Перенести на інший рахунок';

  @override
  String get accountDeleteMoveText =>
      'Баланс і регулярні записи перейдуть разом із ними.';

  @override
  String get accountDeleteAll => 'Видалити і їх';

  @override
  String get accountDeleteAllText =>
      'Його регулярні записи теж буде видалено. Баланси інших рахунків не зміняться.';

  @override
  String get name => 'Назва';

  @override
  String get currency => 'Валюта';

  @override
  String get openingBalance => 'Початковий баланс';

  @override
  String get openingBalanceHint => 'Скільки було до першого запису.';

  @override
  String get openingBalanceCredit =>
      'Борг вводьте зі знаком мінус, наприклад -500.';

  @override
  String get color => 'Колір';

  @override
  String get icon => 'Значок';

  @override
  String colorNumber(String number) {
    return 'Колір $number';
  }

  @override
  String iconNumber(String number) {
    return 'Значок $number';
  }

  @override
  String get categories => 'Категорії';

  @override
  String get categoryAdd => 'Додати категорію';

  @override
  String get categoryEdit => 'Змінити категорію';

  @override
  String get categoriesEmptyTitle => 'Категорій немає';

  @override
  String get categoriesEmptyText =>
      'Додайте категорію, щоб упорядкувати записи.';

  @override
  String get categoryParent => 'Входить до';

  @override
  String get categoryNoParent => 'Нічого, це основна категорія';

  @override
  String get categoryMerge => 'Об’єднати з іншою';

  @override
  String get categoryMergeTitle => 'Об’єднати категорії?';

  @override
  String categoryMergeText(String from, String to) {
    return 'Записи, регулярні записи, підкатегорії та бюджет «$from» перейдуть до «$to». Це не можна скасувати.';
  }

  @override
  String categoryDeleteTitle(String name) {
    return 'Видалити «$name»?';
  }

  @override
  String get categoryDeleteText =>
      'Її бюджет теж буде видалено. Якщо категорію використовують записи, ви виберете, куди їх перенести.';

  @override
  String get budgets => 'Бюджети';

  @override
  String get budgetAdd => 'Додати бюджет';

  @override
  String get budgetEdit => 'Змінити бюджет';

  @override
  String budgetEditNamed(String name) {
    return 'Змінити бюджет $name';
  }

  @override
  String get budgetOverall => 'Усі витрати';

  @override
  String get budgetForCategory => 'Одна категорія';

  @override
  String get budgetLimit => 'Ліміт на місяць';

  @override
  String get budgetLimitInvalid => 'Введіть суму, більшу за нуль.';

  @override
  String get budgetLimitHint =>
      'Новий ліміт діє з цього місяця. Попередні місяці не зміняться.';

  @override
  String get budgetRollover => 'Переносити різницю';

  @override
  String get budgetRolloverText =>
      'Невитрачене додається до наступного місяця, а перевитрата віднімається.';

  @override
  String get budgetDelete => 'Видалити бюджет';

  @override
  String get budgetDeleteTitle => 'Видалити цей бюджет?';

  @override
  String get budgetDeleteText =>
      'Записи залишаться. Ліміти попередніх місяців теж буде видалено.';

  @override
  String get budgetsEmptyTitle => 'Бюджетів ще немає';

  @override
  String get budgetsEmptyText =>
      'Задайте місячний ліміт і завчасно бачте, чи все за планом.';

  @override
  String get budgetsEmptyPast => 'Цього місяця бюджету не було.';

  @override
  String budgetLeft(String amount) {
    return 'Залишилося $amount';
  }

  @override
  String budgetOver(String amount) {
    return 'Перевищено на $amount';
  }

  @override
  String budgetOf(String spent, String limit) {
    return '$spent з $limit';
  }

  @override
  String budgetPace(String amount) {
    return 'За таких темпів: $amount';
  }

  @override
  String budgetCarried(String amount) {
    return 'З попередніх місяців: $amount';
  }

  @override
  String budgetUnconverted(String amount) {
    return 'Не враховано, немає курсу: $amount';
  }

  @override
  String get periodPrevious => 'Попередній період';

  @override
  String get periodNext => 'Наступний період';

  @override
  String get recurring => 'Регулярні';

  @override
  String get rulesTitle => 'Усі регулярні записи';

  @override
  String get rulesEmptyTitle => 'Поки нічого не повторюється';

  @override
  String get rulesEmptyText =>
      'Додайте оренду, зарплату чи підписки один раз і більше не вводьте їх.';

  @override
  String get ruleAdd => 'Додати регулярний запис';

  @override
  String get ruleModeAutomatic => 'автоматично';

  @override
  String get ruleModeAsk => 'з підтвердженням';

  @override
  String ruleDeleteNamed(String name) {
    return 'Видалити $name';
  }

  @override
  String get ruleDeleteTitle => 'Видалити цей регулярний запис?';

  @override
  String get ruleDeleteText => 'Уже створені записи залишаться.';

  @override
  String ruleDeleteFuture(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Минулі записи залишаться. $count запису мають майбутню дату. Видалити і їх?',
      many:
          'Минулі записи залишаться. $count записів мають майбутню дату. Видалити і їх?',
      few:
          'Минулі записи залишаться. $count записи мають майбутню дату. Видалити і їх?',
      one:
          'Минулі записи залишаться. $count запис має майбутню дату. Видалити і його?',
    );
    return '$_temp0';
  }

  @override
  String get ruleDeleteKeep => 'Залишити їх';

  @override
  String get ruleDeleteWithFuture => 'Видалити і їх';

  @override
  String get upcomingTitle => 'Незабаром';

  @override
  String get occurrenceConfirm => 'Додати';

  @override
  String get occurrenceSkip => 'Пропустити';

  @override
  String get editOccurrence => 'Змінити лише цей';

  @override
  String get editRule => 'Змінити все правило';

  @override
  String get editRuleHint => 'Минулі записи не зміняться.';

  @override
  String get spanMonth => 'Місяць';

  @override
  String get spanQuarter => '3 місяці';

  @override
  String get spanYear => 'Рік';

  @override
  String get period => 'Період';

  @override
  String get reportFlow => 'Доходи та витрати';

  @override
  String get reportBalance => 'Баланс';

  @override
  String get reportEmptyTitle => 'Поки немає про що звітувати';

  @override
  String get reportEmptyText => 'Звіти з’являться після перших записів.';

  @override
  String get reportEmptyPeriod => 'За цей період немає доходів і витрат.';

  @override
  String get reportMissingRate =>
      'Бракує курсу, тому кожна валюта показана окремо. Додати курси';

  @override
  String otherCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Інше ($count категорії)',
      many: 'Інше ($count категорій)',
      few: 'Інше ($count категорії)',
      one: 'Інше ($count категорія)',
    );
    return '$_temp0';
  }

  @override
  String get sliceRefunds => 'Повернулося більше, ніж витрачено';

  @override
  String get sliceEven => 'Повернення дорівнює витратам';

  @override
  String get compareSame => 'Стільки ж, як за попередній період';

  @override
  String compareMore(String percent) {
    return 'На $percent більше, ніж за попередній період';
  }

  @override
  String compareLess(String percent) {
    return 'На $percent менше, ніж за попередній період';
  }

  @override
  String get compareNothing => 'За попередній період немає з чим порівняти';

  @override
  String donutSummary(String title, String total, String parts) {
    return '$title: $total. $parts';
  }

  @override
  String donutEmpty(String title) {
    return '$title: за цей період нічого';
  }

  @override
  String flowSemantics(String period, String income, String spending) {
    return '$period: доходи $income, витрати $spending';
  }

  @override
  String balanceSemantics(String date, String amount) {
    return '$date: $amount';
  }

  @override
  String get showTable => 'Показати таблицею';

  @override
  String get rates => 'Курси валют';

  @override
  String get rateAdd => 'Додати курс';

  @override
  String get ratesEmptyTitle => 'Курсів немає';

  @override
  String get ratesEmptyText =>
      'Додайте курс, щоб бачити всі валюти однією сумою. Застосунок не завантажує курси сам.';

  @override
  String rateLine(String from, String rate, String to) {
    return '1 $from = $rate $to';
  }

  @override
  String rateSince(String date) {
    return 'Від $date';
  }

  @override
  String get rateFrom => 'Діє від';

  @override
  String rateValue(String from, String to) {
    return '1 $from у $to';
  }

  @override
  String get rateInvalid => 'Введіть курс, більший за нуль, наприклад 41,25.';

  @override
  String get rateSameCurrency => 'Виберіть валюту, відмінну від основної.';

  @override
  String get rateDeleted => 'Курс видалено';

  @override
  String get settingsMoney => 'Гроші';

  @override
  String get settingsPrivacy => 'Приватність';

  @override
  String get settingsReminders => 'Нагадування';

  @override
  String get settingsData => 'Ваші дані';

  @override
  String get settingsLook => 'Вигляд';

  @override
  String get settingsAbout => 'Про застосунок';

  @override
  String get baseCurrency => 'Основна валюта';

  @override
  String get monthStart => 'Початок місяця';

  @override
  String monthStartDay(String day) {
    return '$day число';
  }

  @override
  String get monthStartText =>
      'Бюджети та звіти рахуються від цього дня, наприклад дня зарплати.';

  @override
  String get hideAmountsText => 'Суми приховано, доки ви їх не покажете.';

  @override
  String get appLock => 'Блокування застосунку';

  @override
  String get appLockText => 'Відбиток, обличчя або PIN пристрою';

  @override
  String get lockAtOnce => 'Одразу';

  @override
  String get lockAfterMinute => 'Через 1 хвилину';

  @override
  String get lockAfterFive => 'Через 5 хвилин';

  @override
  String get remindRecurring => 'Майбутні регулярні записи';

  @override
  String get remindBudgets => 'Бюджети на 80% і 100%';

  @override
  String get remindersDenied =>
      'Сповіщення для Pennyleaf вимкнено. Дозвольте їх у налаштуваннях системи та ввімкніть нагадування.';

  @override
  String get exportCsv => 'Експорт у CSV';

  @override
  String get exportCsvText =>
      'Таблиця для табличних програм. Файл не зашифровано.';

  @override
  String get importCsv => 'Імпорт із CSV';

  @override
  String get theme => 'Тема';

  @override
  String get themeSystem => 'Системна';

  @override
  String get themeLight => 'Світла';

  @override
  String get themeDark => 'Темна';

  @override
  String get language => 'Мова';

  @override
  String get sampleSafe => 'Ваші дані зберігаються окремо.';

  @override
  String get licenses => 'Ліцензії';

  @override
  String get importTitle => 'Перенесіть свою історію';

  @override
  String get importText =>
      'Виберіть файл CSV з банку чи іншого застосунку. Ви все побачите перед збереженням.';

  @override
  String get importChoose => 'Вибрати файл';

  @override
  String get importRunning => 'Імпортуємо…';

  @override
  String importDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Імпортовано $count запису',
      many: 'Імпортовано $count записів',
      few: 'Імпортовано $count записи',
      one: 'Імпортовано $count запис',
    );
    return '$_temp0';
  }

  @override
  String get importDoneText => 'Вони вже у вашому списку.';

  @override
  String get importOwnFile =>
      'Цей файл створив Pennyleaf, тож налаштування не потрібні.';

  @override
  String get importMapping => 'Що в кожній колонці?';

  @override
  String get importAccount => 'Рахунок для рядків без рахунку';

  @override
  String importColumn(String number) {
    return 'Колонка $number';
  }

  @override
  String get importNoColumn => 'Немає у файлі';

  @override
  String get importDateOrder => 'Як записано дати?';

  @override
  String get dateOrderYmd => 'Рік, місяць, день';

  @override
  String get dateOrderDmy => 'День, місяць, рік';

  @override
  String get dateOrderMdy => 'Місяць, день, рік';

  @override
  String get importHeader => 'Перший рядок містить назви';

  @override
  String get importDecimalComma => 'Кома перед копійками';

  @override
  String get importPositiveSpending => 'Додатні суми — це витрати';

  @override
  String get importEncoding => 'Кодування тексту';

  @override
  String get importEncodingAuto => 'Визначити автоматично';

  @override
  String get importNeedsDateOrder =>
      'Дати у файлі можна прочитати по-різному. Виберіть правильний порядок вище.';

  @override
  String get importNeedsColumns => 'Виберіть колонки з датою та сумою.';

  @override
  String get importPreview => 'Перегляд';

  @override
  String importNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нового запису',
      many: '$count нових записів',
      few: '$count нові записи',
      one: '$count новий запис',
      zero: 'Нових записів немає',
    );
    return '$_temp0';
  }

  @override
  String importNewAccounts(String names) {
    return 'Нові рахунки: $names';
  }

  @override
  String get importNewAccountsText =>
      'Вони починаються з нуля. Щоб загальна сума була правильною, згодом укажіть їхній початковий баланс.';

  @override
  String importNewCategories(String names) {
    return 'Нові категорії: $names';
  }

  @override
  String importDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Імпортувати і $count дубліката',
      many: 'Імпортувати і $count дублікатів',
      few: 'Імпортувати і $count дублікати',
      one: 'Імпортувати і $count дублікат',
    );
    return '$_temp0';
  }

  @override
  String get importDuplicatesText =>
      'Такі самі дата, сума, рахунок і отримувач уже є в застосунку.';

  @override
  String importProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count рядка не можна імпортувати:',
      many: '$count рядків не можна імпортувати:',
      few: '$count рядки не можна імпортувати:',
      one: '$count рядок не можна імпортувати:',
    );
    return '$_temp0';
  }

  @override
  String importProblemLine(String line, String problem) {
    return 'Рядок $line: $problem';
  }

  @override
  String importProblemsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'і ще $count',
      many: 'і ще $count',
      few: 'і ще $count',
      one: 'і ще $count',
    );
    return '$_temp0';
  }

  @override
  String importAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Імпортувати $count запису',
      many: 'Імпортувати $count записів',
      few: 'Імпортувати $count записи',
      one: 'Імпортувати $count запис',
      zero: 'Нічого імпортувати',
    );
    return '$_temp0';
  }

  @override
  String get csvBadDate => 'дату не вдалося прочитати';

  @override
  String get csvBadAmount => 'суму не вдалося прочитати';

  @override
  String get csvZeroAmount => 'сума дорівнює нулю';

  @override
  String get csvBadCurrency => 'невідомий код валюти';

  @override
  String get csvCurrencyMismatch => 'рахунок має іншу валюту';

  @override
  String get csvIncomplete => 'бракує даних';

  @override
  String get csvTextTooLong => 'текст задовгий';

  @override
  String remindTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Сьогодні $count регулярного запису',
      many: 'Сьогодні $count регулярних записів',
      few: 'Сьогодні $count регулярні записи',
      one: 'Сьогодні $count регулярний запис',
    );
    return '$_temp0';
  }

  @override
  String get remindPrivate => 'Відкрийте Pennyleaf, щоб переглянути.';

  @override
  String get remindBudgetPrivate => 'Бюджет';

  @override
  String get remindBudgetNear => 'Використано 80% бюджету.';

  @override
  String get remindBudgetOver => 'Бюджет вичерпано.';

  @override
  String get sync => 'Синхронізація';

  @override
  String get syncIntro =>
      'Обліковий запис узгоджує ваші пристрої. Сервер зберігає ваші записи, але без наскрізного шифрування.';

  @override
  String get syncFirst => 'Завантажуємо ваші дані…';

  @override
  String get signIn => 'Увійти';

  @override
  String get signUp => 'Створити обліковий запис';

  @override
  String get email => 'Електронна пошта';

  @override
  String get forgotPassword => 'Забули пароль?';

  @override
  String get resetSent =>
      'Якщо для цієї адреси є обліковий запис, лист із посиланням уже в дорозі.';

  @override
  String get newPassword => 'Новий пароль';

  @override
  String get accountConfirmEmail =>
      'Відкрийте посилання в листі, а потім увійдіть.';

  @override
  String get accountWrongCredentials => 'Неправильна пошта або пароль.';

  @override
  String get accountEmailTaken =>
      'Для цієї адреси вже є обліковий запис. Увійдіть.';

  @override
  String get accountWeakPassword =>
      'Виберіть інший пароль, щонайменше 8 символів.';

  @override
  String get accountInvalidEmail => 'Введіть дійсну адресу електронної пошти.';

  @override
  String get accountNotConfirmed =>
      'Спершу підтвердьте адресу за посиланням у листі.';

  @override
  String get accountTooMany => 'Забагато спроб. Зачекайте кілька хвилин.';

  @override
  String get accountOffline =>
      'Немає з’єднання із сервером. Спробуйте, коли буде інтернет.';

  @override
  String get accountFailed =>
      'Сервер не зміг цього зробити. Спробуйте пізніше.';

  @override
  String get syncRunning => 'Синхронізуємо…';

  @override
  String get syncUpToDate => 'Усе синхронізовано';

  @override
  String syncWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count зміни чекають на надсилання',
      many: '$count змін чекають на надсилання',
      few: '$count зміни чекають на надсилання',
      one: '$count зміна чекає на надсилання',
    );
    return '$_temp0';
  }

  @override
  String syncRefused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Сервер відхилив $count зміни. Вони залишаються на пристрої. Змініть записи, щоб спробувати ще раз.',
      many:
          'Сервер відхилив $count змін. Вони залишаються на пристрої. Змініть записи, щоб спробувати ще раз.',
      few:
          'Сервер відхилив $count зміни. Вони залишаються на пристрої. Змініть записи, щоб спробувати ще раз.',
      one:
          'Сервер відхилив $count зміну. Вона залишається на пристрої. Змініть запис, щоб спробувати ще раз.',
    );
    return '$_temp0';
  }

  @override
  String syncLast(String time) {
    return 'Востаннє: $time';
  }

  @override
  String get syncNow => 'Синхронізувати зараз';

  @override
  String get syncOffline =>
      'Немає з’єднання. Зміни збережено, їх буде надіслано пізніше.';

  @override
  String get syncSignedOut =>
      'Сеанс завершено. Увійдіть знову, щоб продовжити синхронізацію.';

  @override
  String get syncUpdateApp =>
      'Оновіть застосунок, щоб продовжити. Інший пристрій уже має новішу версію.';

  @override
  String get syncUpdateServer =>
      'Перш ніж ця версія зможе синхронізуватися, треба оновити сервер.';

  @override
  String get syncFailed => 'Синхронізація не завершилася. Буде ще одна спроба.';

  @override
  String get copyTitle => 'Скопіювати дані цього пристрою в обліковий запис?';

  @override
  String get copyText =>
      'Ваші рахунки й записи залишаться й на пристрої. В обліковому записі нічого не буде замінено.';

  @override
  String get copyAction => 'Копіювати';

  @override
  String get copyNotDone => 'Нічого не скопійовано.';

  @override
  String get copyDone =>
      'Дані цього пристрою тепер у вашому обліковому записі.';

  @override
  String get signOut => 'Вийти';

  @override
  String get signOutTitle => 'Вийти?';

  @override
  String get signOutText =>
      'Залишити дані цього облікового запису на пристрої? Вони відкриються, коли ви знову ввійдете.';

  @override
  String signOutUnsynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count зміни ще не надіслано. Їх буде втрачено, якщо прибрати дані.',
      many:
          '$count змін ще не надіслано. Їх буде втрачено, якщо прибрати дані.',
      few:
          '$count зміни ще не надіслано. Їх буде втрачено, якщо прибрати дані.',
      one:
          '$count зміну ще не надіслано. Її буде втрачено, якщо прибрати дані.',
    );
    return '$_temp0';
  }

  @override
  String get signOutKeep => 'Залишити';

  @override
  String get signOutRemove => 'Прибрати';

  @override
  String get accountDeletion => 'Видалити обліковий запис';

  @override
  String get accountDeletionTitle => 'Видалити обліковий запис?';

  @override
  String get accountDeletionText =>
      'Сервер видалить обліковий запис і всі його дані, а цей пристрій прибере свою копію. Скасувати це неможливо. Якщо дані ще потрібні, спершу створіть резервну копію.';

  @override
  String get conflicts => 'Конфлікти';

  @override
  String conflictsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count версії замінено',
      many: '$count версій замінено',
      few: '$count версії замінено',
      one: '$count версію замінено',
      zero: 'Немає',
    );
    return '$_temp0';
  }

  @override
  String get conflictsText =>
      'Ці версії поступилися змінам з іншого пристрою. Вони не враховуються, доки ви їх не відновите.';

  @override
  String get conflictsEmptyTitle => 'Конфліктів немає';

  @override
  String get conflictsEmptyText =>
      'Якщо два пристрої змінять один запис, тут з’явиться версія, що поступилася.';

  @override
  String get conflictReplaced => 'Замінено іншим пристроєм';

  @override
  String get conflictDeleted => 'Видалено на іншому пристрої';

  @override
  String get conflictRestore => 'Відновити цю версію';

  @override
  String get conflictDismiss => 'Прибрати';
}
