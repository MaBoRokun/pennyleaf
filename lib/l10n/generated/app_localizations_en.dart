// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Pennyleaf';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get undo => 'Undo';

  @override
  String get edit => 'Edit';

  @override
  String get retry => 'Try again';

  @override
  String get continueAction => 'Continue';

  @override
  String get discard => 'Discard';

  @override
  String get seeAll => 'See all';

  @override
  String get add => 'Add';

  @override
  String get amountHidden => 'Amount hidden';

  @override
  String get loading => 'Loading';

  @override
  String get lockTitle => 'Pennyleaf is locked';

  @override
  String get lockReason => 'Unlock Pennyleaf';

  @override
  String get unlock => 'Unlock';

  @override
  String get lockCancelled =>
      'Unlocking was cancelled. Press Unlock to try again.';

  @override
  String get lockLockedOut =>
      'Too many attempts. Wait a moment, or unlock with your PIN, pattern or password.';

  @override
  String get lockNoCredentials =>
      'This device has no screen lock. Set one up in the system settings, then come back.';

  @override
  String get lockUnavailable =>
      'The device could not check your identity. Restart it and try again.';

  @override
  String get problemZeroAmount => 'Enter an amount other than zero.';

  @override
  String get problemAmountTooLarge =>
      'This amount is too large. Enter a smaller one.';

  @override
  String get problemSameAccount => 'Choose two different accounts.';

  @override
  String get problemMissingReceiver =>
      'Choose the receiving account and amount.';

  @override
  String get problemTransferAmounts => 'Check both amounts of this transfer.';

  @override
  String get problemSplitMismatch =>
      'The parts do not add up to the total. Change them or the total.';

  @override
  String get problemMissingCategory => 'Choose a category.';

  @override
  String get problemTextTooLong =>
      'The text is too long. Shorten the payee, note or tags.';

  @override
  String get failureInvalidName => 'Enter a name of up to 80 characters.';

  @override
  String failureCurrencyLocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The currency cannot change, because this account has $count entries. Create a new account instead.',
      one: 'The currency cannot change, because this account has 1 entry. Create a new account instead.',
    );
    return '$_temp0';
  }

  @override
  String get failureDifferentCurrencies =>
      'These two use different currencies. Choose one with the same currency.';

  @override
  String failureCategoryInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries use this category. Merge it into another category instead.',
      one:
          '1 entry uses this category. Merge it into another category instead.',
    );
    return '$_temp0';
  }

  @override
  String get failureCategoryLevel =>
      'This would break the two category levels. Move or merge the subcategories first.';

  @override
  String get failureBudgetExists =>
      'This category already has a budget. Edit that one instead.';

  @override
  String get failureTotalTooLarge =>
      'The total would be too large to stay exact. Check the amount.';

  @override
  String get failureNotFound =>
      'This entry no longer exists. Go back and refresh the list.';

  @override
  String get failureStorageFull =>
      'Your device is out of storage, so nothing was saved. Free some space and try again.';

  @override
  String get failureBackupUnreadable =>
      'This is not a Pennyleaf backup, or the file is damaged. Your data has not changed. Choose another file.';

  @override
  String get failureBackupPassword =>
      'The password is wrong or the file was changed. Your data has not changed. Check the password and try again.';

  @override
  String get failureBackupTooNew =>
      'A newer version of Pennyleaf made this backup. Update the app, then restore it.';

  @override
  String get failureFileUnreadable =>
      'This file is empty or not a table. Choose a CSV file.';

  @override
  String get failureCancelled => 'Cancelled. Nothing was saved.';

  @override
  String get failureUnexpected =>
      'Something went wrong and nothing was saved. Try again.';

  @override
  String get welcomeTitle => 'Know where your money goes';

  @override
  String get welcomeText =>
      'Everything stays on this device, encrypted. No account needed.';

  @override
  String get welcomeCurrency => 'Your main currency';

  @override
  String get welcomeStart => 'Start';

  @override
  String get welcomeSample => 'Explore with sample data';

  @override
  String get welcomeRestore => 'Restore a backup';

  @override
  String get sampleBanner =>
      'You are looking at sample data. It starts over every day.';

  @override
  String get sampleLeave => 'Use my own';

  @override
  String get demoBanner =>
      'Web demo with sample data. App lock, reminders and sync work only in the phone app.';

  @override
  String get recoveryTitle => 'Your data cannot be opened';

  @override
  String get recoveryKeyLost =>
      'The key that protects your data is missing on this device. This happens after some system resets. Your files are still here, but they cannot be read without the key.';

  @override
  String get recoveryUnreadable =>
      'The data file is damaged or cannot be read. Restarting the device sometimes helps.';

  @override
  String get recoveryRestore => 'Restore from a backup';

  @override
  String get recoveryFresh => 'Start with an empty app';

  @override
  String get recoveryFreshTitle => 'Start over?';

  @override
  String get recoveryFreshText =>
      'The app starts empty. The unreadable files are kept on this device, but the app will not use them.';

  @override
  String get recoveryFreshAction => 'Start over';

  @override
  String get navHome => 'Overview';

  @override
  String get navTransactions => 'Entries';

  @override
  String get navPlan => 'Plan';

  @override
  String get navReports => 'Reports';

  @override
  String get settings => 'Settings';

  @override
  String get hideAmounts => 'Hide amounts';

  @override
  String get showAmounts => 'Show amounts';

  @override
  String get addTransaction => 'Add entry';

  @override
  String get currencySearch => 'Search currencies';

  @override
  String get restoreRunning => 'Restoring…';

  @override
  String get restoreDone => 'Your data is restored.';

  @override
  String get password => 'Password';

  @override
  String get passwordRepeat => 'Repeat the password';

  @override
  String get passwordTitle => 'Password of this backup';

  @override
  String get passwordNewTitle => 'Protect the backup';

  @override
  String get passwordWarning =>
      'Without this password nobody can open the backup, including you. It cannot be reset.';

  @override
  String get passwordEmpty => 'Enter the password.';

  @override
  String get passwordTooShort => 'Use at least 8 characters.';

  @override
  String get passwordMismatch => 'The passwords are different.';

  @override
  String get passwordShow => 'Show password';

  @override
  String get passwordHide => 'Hide password';

  @override
  String get exportSave => 'Save to a file';

  @override
  String get exportShare => 'Share';

  @override
  String get exportRunning => 'Preparing the file…';

  @override
  String exportSaved(String name) {
    return 'Saved $name';
  }

  @override
  String get exportFailed =>
      'The file could not be written. Choose another place and try again.';

  @override
  String get backupTitle => 'Backup';

  @override
  String get backupText =>
      'A backup is one encrypted file with everything in the app. Keep it somewhere other than this phone.';

  @override
  String get backupCreate => 'Create a backup';

  @override
  String get restoreText =>
      'Restoring replaces everything in the app with the content of the file.';

  @override
  String get restoreAction => 'Restore';

  @override
  String get restoreConfirmTitle => 'Replace all current data?';

  @override
  String get restoreConfirmText =>
      'Everything in the app now will be replaced by the backup. Create a backup of the current data first if you may need it.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get done => 'Done';

  @override
  String get remove => 'Remove';

  @override
  String get less => 'Less';

  @override
  String get more => 'More';

  @override
  String get paste => 'Paste';

  @override
  String get date => 'Date';

  @override
  String get amount => 'Amount';

  @override
  String get amountSent => 'You send';

  @override
  String get amountReceived => 'They receive';

  @override
  String get amountInvalid => 'Not an amount';

  @override
  String get amountDivisionByZero => 'Cannot divide by zero';

  @override
  String get pasteFailed => 'The copied text is not an amount.';

  @override
  String get keySeparator => 'Decimal separator';

  @override
  String get keyBackspace => 'Delete last digit. Hold to clear.';

  @override
  String get keyDivide => 'Divide';

  @override
  String get keyMultiply => 'Multiply';

  @override
  String get keyMinus => 'Minus';

  @override
  String get keyPlus => 'Plus';

  @override
  String get kindExpense => 'Expense';

  @override
  String get kindIncome => 'Income';

  @override
  String get kindTransfer => 'Transfer';

  @override
  String get kindAdjustment => 'Balance adjustment';

  @override
  String get account => 'Account';

  @override
  String get fromAccount => 'From account';

  @override
  String get toAccount => 'To account';

  @override
  String get chooseAccount => 'Choose an account';

  @override
  String get chooseReceiver => 'Where to?';

  @override
  String get swapAccounts => 'Swap accounts';

  @override
  String get category => 'Category';

  @override
  String get chooseCategory => 'Choose';

  @override
  String get split => 'Split';

  @override
  String get splitTitle => 'Split between categories';

  @override
  String get splitNeedsAmount => 'Enter the total first.';

  @override
  String splitTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String get splitAdd => 'Add a part';

  @override
  String get splitRemove => 'Remove this part';

  @override
  String get splitFillRest => 'Put the rest here';

  @override
  String splitRest(String amount) {
    return 'Left to divide: $amount';
  }

  @override
  String get splitComplete => 'The parts match the total.';

  @override
  String get payee => 'Payee';

  @override
  String get note => 'Note';

  @override
  String get tags => 'Tags';

  @override
  String get tagsHint => 'Separate with commas';

  @override
  String get refund => 'Refund';

  @override
  String get refundHint => 'Money came back, so it reduces spending.';

  @override
  String get incomeReturned => 'Returned income';

  @override
  String get incomeReturnedHint => 'You paid it back, so it reduces income.';

  @override
  String get editTransaction => 'Edit entry';

  @override
  String get transactionDeleted => 'Entry deleted';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get discardText => 'What you entered will be lost.';

  @override
  String get draftRestored => 'Your unsaved entry is back.';

  @override
  String get notFoundTitle => 'Nothing here';

  @override
  String get repeat => 'Repeat';

  @override
  String get daily => 'Daily';

  @override
  String get weekly => 'Weekly';

  @override
  String get monthly => 'Monthly';

  @override
  String get yearly => 'Yearly';

  @override
  String everyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Every day',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Every week',
    );
    return '$_temp0';
  }

  @override
  String everyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Every month',
    );
    return '$_temp0';
  }

  @override
  String everyYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
      one: 'Every year',
    );
    return '$_temp0';
  }

  @override
  String get endNever => 'No end';

  @override
  String get endOnDate => 'Until a date';

  @override
  String endUntil(String date) {
    return 'Until $date';
  }

  @override
  String get endAfterCount => 'A number of times';

  @override
  String times(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get ruleAutomatic => 'Add automatically';

  @override
  String get ruleAutomaticOn => 'Entries appear on their date.';

  @override
  String get ruleAutomaticOff => 'You confirm each entry first.';

  @override
  String get ruleNew => 'New recurring entry';

  @override
  String get ruleEdit => 'Edit recurring entry';

  @override
  String splitInto(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String accountDeletedName(String name) {
    return '$name (deleted)';
  }

  @override
  String get searchHint => 'Search payee, note or tag';

  @override
  String get filters => 'Filters';

  @override
  String get filtersActive => 'Filters, active';

  @override
  String get filtersClear => 'Clear';

  @override
  String get filtersApply => 'Show';

  @override
  String get clear => 'Clear';

  @override
  String get any => 'Any';

  @override
  String get dateRange => 'Dates';

  @override
  String get amountFrom => 'Amount from';

  @override
  String get amountTo => 'Amount to';

  @override
  String get transactionsEmptyTitle => 'No entries yet';

  @override
  String get transactionsEmptyText =>
      'Add your first expense. It takes a few seconds.';

  @override
  String get searchEmptyTitle => 'Nothing found';

  @override
  String get searchEmptyText => 'Try other words or fewer filters.';

  @override
  String get loadFailedTitle => 'This could not be loaded';

  @override
  String get loadFailedText =>
      'Your data is safe. Go back and open this screen again.';

  @override
  String get totalBalance => 'Total balance';

  @override
  String addRateForTotal(String currency) {
    return 'Add exchange rates to see one total in $currency';
  }

  @override
  String get spending => 'Spending';

  @override
  String get income => 'Income';

  @override
  String get recent => 'Recent';

  @override
  String get draftWaiting => 'You have an unsaved entry.';

  @override
  String get waitingTitle => 'Waiting for you';

  @override
  String get accounts => 'Accounts';

  @override
  String get accountAdd => 'Add account';

  @override
  String get accountEdit => 'Edit account';

  @override
  String get accountsEmptyTitle => 'Where is your money?';

  @override
  String get accountsEmptyText =>
      'Add your first account: a card, cash or savings.';

  @override
  String get accountCash => 'Cash';

  @override
  String get accountCard => 'Card';

  @override
  String get accountSavings => 'Savings';

  @override
  String get accountCredit => 'Credit';

  @override
  String get accountNoEntries => 'No entries on this account yet.';

  @override
  String get reorder => 'Drag to reorder';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Move out of the archive';

  @override
  String get archived => 'Archived';

  @override
  String get adjustBalance => 'Correct the balance';

  @override
  String get adjustBalanceText =>
      'Enter how much is really there. The difference is added as a visible entry.';

  @override
  String get adjustBalanceField => 'Real balance';

  @override
  String accountDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get accountDeleteEmpty => 'This account has no entries.';

  @override
  String accountDeleteText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'It has $count entries. What should happen to them?',
      one: 'It has 1 entry. What should happen to it?',
    );
    return '$_temp0';
  }

  @override
  String get accountDeleteMove => 'Move them to another account';

  @override
  String get accountDeleteMoveText =>
      'The balance and recurring entries move with them.';

  @override
  String get accountDeleteAll => 'Delete them too';

  @override
  String get accountDeleteAllText =>
      'Its recurring entries are deleted as well. Balances of your other accounts stay the same.';

  @override
  String get name => 'Name';

  @override
  String get currency => 'Currency';

  @override
  String get openingBalance => 'Opening balance';

  @override
  String get openingBalanceHint =>
      'How much was there before your first entry.';

  @override
  String get openingBalanceCredit =>
      'Enter debt as a negative amount, such as -500.';

  @override
  String get color => 'Color';

  @override
  String get icon => 'Icon';

  @override
  String colorNumber(String number) {
    return 'Color $number';
  }

  @override
  String iconNumber(String number) {
    return 'Icon $number';
  }

  @override
  String get categories => 'Categories';

  @override
  String get categoryAdd => 'Add category';

  @override
  String get categoryEdit => 'Edit category';

  @override
  String get categoriesEmptyTitle => 'No categories';

  @override
  String get categoriesEmptyText => 'Add one to sort your entries.';

  @override
  String get categoryParent => 'Part of';

  @override
  String get categoryNoParent => 'Nothing, it is a main category';

  @override
  String get categoryMerge => 'Merge into another';

  @override
  String get categoryMergeTitle => 'Merge categories?';

  @override
  String categoryMergeText(String from, String to) {
    return 'Entries, recurring entries, subcategories and the budget of “$from” move to “$to”. This cannot be undone.';
  }

  @override
  String categoryDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get categoryDeleteText =>
      'Its budget is deleted too. If entries use this category, you choose where they go.';

  @override
  String get budgets => 'Budgets';

  @override
  String get budgetAdd => 'Add budget';

  @override
  String get budgetEdit => 'Edit budget';

  @override
  String budgetEditNamed(String name) {
    return 'Edit budget $name';
  }

  @override
  String get budgetOverall => 'All spending';

  @override
  String get budgetForCategory => 'One category';

  @override
  String get budgetLimit => 'Limit per month';

  @override
  String get budgetLimitInvalid => 'Enter an amount above zero.';

  @override
  String get budgetLimitHint =>
      'The new limit applies from this month. Earlier months keep theirs.';

  @override
  String get budgetRollover => 'Carry over the difference';

  @override
  String get budgetRolloverText =>
      'What you do not spend is added to the next month. Overspending is taken from it.';

  @override
  String get budgetDelete => 'Delete budget';

  @override
  String get budgetDeleteTitle => 'Delete this budget?';

  @override
  String get budgetDeleteText =>
      'Your entries stay. The limits of earlier months are deleted too.';

  @override
  String get budgetsEmptyTitle => 'No budgets yet';

  @override
  String get budgetsEmptyText =>
      'Set a monthly limit and see early whether you are on track.';

  @override
  String get budgetsEmptyPast => 'There was no budget in this month.';

  @override
  String budgetLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetOver(String amount) {
    return '$amount over';
  }

  @override
  String budgetOf(String spent, String limit) {
    return '$spent of $limit';
  }

  @override
  String budgetPace(String amount) {
    return 'At this pace: $amount';
  }

  @override
  String budgetCarried(String amount) {
    return 'From earlier months: $amount';
  }

  @override
  String budgetUnconverted(String amount) {
    return 'Not included, no exchange rate: $amount';
  }

  @override
  String get periodPrevious => 'Previous period';

  @override
  String get periodNext => 'Next period';

  @override
  String get recurring => 'Recurring';

  @override
  String get rulesTitle => 'All recurring entries';

  @override
  String get rulesEmptyTitle => 'Nothing repeats yet';

  @override
  String get rulesEmptyText =>
      'Add rent, salary or subscriptions once and stop typing them.';

  @override
  String get ruleAdd => 'Add recurring entry';

  @override
  String get ruleModeAutomatic => 'automatic';

  @override
  String get ruleModeAsk => 'asks first';

  @override
  String ruleDeleteNamed(String name) {
    return 'Delete $name';
  }

  @override
  String get ruleDeleteTitle => 'Delete this recurring entry?';

  @override
  String get ruleDeleteText => 'Entries it already created stay.';

  @override
  String ruleDeleteFuture(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Past entries stay. $count entries are dated in the future. Delete them too?',
      one: 'Past entries stay. 1 entry is dated in the future. Delete it too?',
    );
    return '$_temp0';
  }

  @override
  String get ruleDeleteKeep => 'Keep them';

  @override
  String get ruleDeleteWithFuture => 'Delete them too';

  @override
  String get upcomingTitle => 'Coming up';

  @override
  String get occurrenceConfirm => 'Add it';

  @override
  String get occurrenceSkip => 'Skip';

  @override
  String get editOccurrence => 'Edit only this one';

  @override
  String get editRule => 'Edit the whole rule';

  @override
  String get editRuleHint => 'Past entries do not change.';

  @override
  String get spanMonth => 'Month';

  @override
  String get spanQuarter => '3 months';

  @override
  String get spanYear => 'Year';

  @override
  String get period => 'Period';

  @override
  String get reportFlow => 'Income and spending';

  @override
  String get reportBalance => 'Balance';

  @override
  String get reportEmptyTitle => 'Nothing to report yet';

  @override
  String get reportEmptyText => 'Reports appear after your first entries.';

  @override
  String get reportEmptyPeriod => 'No income or spending in this period.';

  @override
  String get reportMissingRate =>
      'An exchange rate is missing, so each currency is shown separately. Add rates';

  @override
  String otherCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Other ($count categories)',
    );
    return '$_temp0';
  }

  @override
  String get sliceRefunds => 'More came back than was spent';

  @override
  String get sliceEven => 'Refunds equal the spending';

  @override
  String get compareSame => 'Same as the previous period';

  @override
  String compareMore(String percent) {
    return '$percent more than the previous period';
  }

  @override
  String compareLess(String percent) {
    return '$percent less than the previous period';
  }

  @override
  String get compareNothing => 'Nothing to compare with in the previous period';

  @override
  String donutSummary(String title, String total, String parts) {
    return '$title: $total. $parts';
  }

  @override
  String donutEmpty(String title) {
    return '$title: nothing in this period';
  }

  @override
  String flowSemantics(String period, String income, String spending) {
    return '$period: income $income, spending $spending';
  }

  @override
  String balanceSemantics(String date, String amount) {
    return '$date: $amount';
  }

  @override
  String get showTable => 'Show as a table';

  @override
  String get rates => 'Exchange rates';

  @override
  String get rateAdd => 'Add rate';

  @override
  String get ratesEmptyTitle => 'No exchange rates';

  @override
  String get ratesEmptyText =>
      'Add a rate to see all currencies in one total. The app never looks rates up.';

  @override
  String rateLine(String from, String rate, String to) {
    return '1 $from = $rate $to';
  }

  @override
  String rateSince(String date) {
    return 'From $date';
  }

  @override
  String get rateFrom => 'Valid from';

  @override
  String rateValue(String from, String to) {
    return '1 $from in $to';
  }

  @override
  String get rateInvalid => 'Enter a rate above zero, such as 41.25.';

  @override
  String get rateSameCurrency => 'Choose a currency other than your main one.';

  @override
  String get rateDeleted => 'Rate deleted';

  @override
  String get settingsMoney => 'Money';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get settingsData => 'Your data';

  @override
  String get settingsLook => 'Appearance';

  @override
  String get settingsAbout => 'About';

  @override
  String get baseCurrency => 'Main currency';

  @override
  String get monthStart => 'Start of the month';

  @override
  String monthStartDay(String day) {
    return 'Day $day';
  }

  @override
  String get monthStartText =>
      'Budgets and reports count from this day, for example your payday.';

  @override
  String get hideAmountsText => 'Amounts are masked until you show them again.';

  @override
  String get appLock => 'App lock';

  @override
  String get appLockText => 'Fingerprint, face or the device PIN';

  @override
  String get lockAtOnce => 'At once';

  @override
  String get lockAfterMinute => 'After 1 minute';

  @override
  String get lockAfterFive => 'After 5 minutes';

  @override
  String get remindRecurring => 'Upcoming recurring entries';

  @override
  String get remindBudgets => 'Budgets at 80% and 100%';

  @override
  String get remindersDenied =>
      'Notifications are off for Pennyleaf. Allow them in the system settings, then turn this on.';

  @override
  String get exportCsv => 'Export to CSV';

  @override
  String get exportCsvText =>
      'A table for spreadsheet programs. It is not encrypted.';

  @override
  String get importCsv => 'Import from CSV';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get sampleSafe => 'Your own data stays separate.';

  @override
  String get licenses => 'Licenses';

  @override
  String get importTitle => 'Bring your history with you';

  @override
  String get importText =>
      'Choose a CSV file from your bank or another app. You see everything before it is saved.';

  @override
  String get importChoose => 'Choose a file';

  @override
  String get importRunning => 'Importing…';

  @override
  String importDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries imported',
      one: '1 entry imported',
    );
    return '$_temp0';
  }

  @override
  String get importDoneText => 'They are in your list now.';

  @override
  String get importOwnFile =>
      'This file was made by Pennyleaf, so no settings are needed.';

  @override
  String get importMapping => 'What is in each column?';

  @override
  String get importAccount => 'Account for rows without one';

  @override
  String importColumn(String number) {
    return 'Column $number';
  }

  @override
  String get importNoColumn => 'Not in the file';

  @override
  String get importDateOrder => 'How are dates written?';

  @override
  String get dateOrderYmd => 'Year, month, day';

  @override
  String get dateOrderDmy => 'Day, month, year';

  @override
  String get dateOrderMdy => 'Month, day, year';

  @override
  String get importHeader => 'The first row contains names';

  @override
  String get importDecimalComma => 'Comma before decimals';

  @override
  String get importPositiveSpending => 'Positive amounts are spending';

  @override
  String get importEncoding => 'Text encoding';

  @override
  String get importEncodingAuto => 'Detect automatically';

  @override
  String get importNeedsDateOrder =>
      'Dates in this file can be read in more than one way. Choose the right order above.';

  @override
  String get importNeedsColumns =>
      'Choose the columns with the date and the amount.';

  @override
  String get importPreview => 'Preview';

  @override
  String importNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new entries',
      one: '1 new entry',
      zero: 'No new entries',
    );
    return '$_temp0';
  }

  @override
  String importNewAccounts(String names) {
    return 'New accounts: $names';
  }

  @override
  String get importNewAccountsText =>
      'They start at zero. Set their opening balance later to get the right total.';

  @override
  String importNewCategories(String names) {
    return 'New categories: $names';
  }

  @override
  String importDuplicates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count duplicates too',
      one: 'Import 1 duplicate too',
    );
    return '$_temp0';
  }

  @override
  String get importDuplicatesText =>
      'The same date, amount, account and payee are already in the app.';

  @override
  String importProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows cannot be imported:',
      one: '1 row cannot be imported:',
    );
    return '$_temp0';
  }

  @override
  String importProblemLine(String line, String problem) {
    return 'Line $line: $problem';
  }

  @override
  String importProblemsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
    );
    return '$_temp0';
  }

  @override
  String importAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count entries',
      one: 'Import 1 entry',
      zero: 'Nothing to import',
    );
    return '$_temp0';
  }

  @override
  String get csvBadDate => 'the date is not readable';

  @override
  String get csvBadAmount => 'the amount is not readable';

  @override
  String get csvZeroAmount => 'the amount is zero';

  @override
  String get csvBadCurrency => 'the currency code is unknown';

  @override
  String get csvCurrencyMismatch => 'the account uses another currency';

  @override
  String get csvIncomplete => 'something is missing';

  @override
  String get csvTextTooLong => 'a text is too long';

  @override
  String remindTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recurring entries are due today',
      one: 'A recurring entry is due today',
    );
    return '$_temp0';
  }

  @override
  String get remindPrivate => 'Open Pennyleaf to see it.';

  @override
  String get remindBudgetPrivate => 'A budget';

  @override
  String get remindBudgetNear => '80% of the budget is used.';

  @override
  String get remindBudgetOver => 'The budget is used up.';

  @override
  String get sync => 'Sync';

  @override
  String get syncIntro =>
      'An account keeps your own devices in step. The server stores your entries, but they are not end-to-end encrypted.';

  @override
  String get syncFirst => 'Fetching your data…';

  @override
  String get signIn => 'Sign in';

  @override
  String get signUp => 'Create account';

  @override
  String get email => 'Email';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get resetSent =>
      'If there is an account for this address, an email with a link is on its way.';

  @override
  String get newPassword => 'New password';

  @override
  String get accountConfirmEmail =>
      'Open the link in the email we sent you, then sign in.';

  @override
  String get accountWrongCredentials => 'The email or password is wrong.';

  @override
  String get accountEmailTaken =>
      'There is an account for this address already. Sign in instead.';

  @override
  String get accountWeakPassword =>
      'Choose a different password with at least 8 characters.';

  @override
  String get accountInvalidEmail => 'Enter a valid email address.';

  @override
  String get accountNotConfirmed =>
      'Confirm your address with the link in the email first.';

  @override
  String get accountTooMany => 'Too many attempts. Wait a few minutes.';

  @override
  String get accountOffline =>
      'There is no connection to the server. Try again when you are online.';

  @override
  String get accountFailed => 'The server could not do this. Try again later.';

  @override
  String get syncRunning => 'Syncing…';

  @override
  String get syncUpToDate => 'Everything is synced';

  @override
  String syncWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes wait to be sent',
      one: '1 change waits to be sent',
    );
    return '$_temp0';
  }

  @override
  String syncRefused(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The server refused $count changes. They stay on this device. Edit the entries to try again.',
      one: 'The server refused 1 change. It stays on this device. Edit the entry to try again.',
    );
    return '$_temp0';
  }

  @override
  String syncLast(String time) {
    return 'Last synced $time';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncOffline =>
      'No connection. Your changes are safe and will be sent later.';

  @override
  String get syncSignedOut =>
      'Your session ended. Sign in again to continue syncing.';

  @override
  String get syncUpdateApp =>
      'Update the app to continue syncing. Another device already uses a newer version.';

  @override
  String get syncUpdateServer =>
      'The server has to be updated before this version can sync.';

  @override
  String get syncFailed => 'Sync did not finish. It will be tried again.';

  @override
  String get copyTitle => 'Copy the data of this device into the account?';

  @override
  String get copyText =>
      'Your accounts and entries stay on this device as well. Nothing in the account is replaced.';

  @override
  String get copyAction => 'Copy';

  @override
  String get copyNotDone => 'Nothing was copied.';

  @override
  String get copyDone => 'The data of this device is in your account now.';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutText =>
      'Do you want to keep the data of this account on this device? It opens again when you sign in.';

  @override
  String signOutUnsynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes have not been sent yet. They are lost if you remove the data.',
      one: '1 change has not been sent yet. It is lost if you remove the data.',
    );
    return '$_temp0';
  }

  @override
  String get signOutKeep => 'Keep';

  @override
  String get signOutRemove => 'Remove';

  @override
  String get accountDeletion => 'Delete account';

  @override
  String get accountDeletionTitle => 'Delete your account?';

  @override
  String get accountDeletionText =>
      'The server deletes your account and all of its data, and this device removes its copy. This cannot be undone. Create a backup first if you want to keep the data.';

  @override
  String get conflicts => 'Conflicts';

  @override
  String conflictsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count versions were replaced',
      one: '1 version was replaced',
      zero: 'No conflicts',
    );
    return '$_temp0';
  }

  @override
  String get conflictsText =>
      'These versions lost, because another device changed the same thing. Nothing here is counted until you restore it.';

  @override
  String get conflictsEmptyTitle => 'No conflicts';

  @override
  String get conflictsEmptyText =>
      'When two devices change the same entry, the version that lost appears here.';

  @override
  String get conflictReplaced => 'Replaced by another device';

  @override
  String get conflictDeleted => 'Deleted on another device';

  @override
  String get conflictRestore => 'Restore this version';

  @override
  String get conflictDismiss => 'Dismiss';
}
