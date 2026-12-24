import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('uk'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Pennyleaf'**
  String get appName;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @amountHidden.
  ///
  /// In en, this message translates to:
  /// **'Amount hidden'**
  String get amountHidden;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @lockTitle.
  ///
  /// In en, this message translates to:
  /// **'Pennyleaf is locked'**
  String get lockTitle;

  /// No description provided for @lockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Pennyleaf'**
  String get lockReason;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @lockCancelled.
  ///
  /// In en, this message translates to:
  /// **'Unlocking was cancelled. Press Unlock to try again.'**
  String get lockCancelled;

  /// No description provided for @lockLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a moment, or unlock with your PIN, pattern or password.'**
  String get lockLockedOut;

  /// No description provided for @lockNoCredentials.
  ///
  /// In en, this message translates to:
  /// **'This device has no screen lock. Set one up in the system settings, then come back.'**
  String get lockNoCredentials;

  /// No description provided for @lockUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The device could not check your identity. Restart it and try again.'**
  String get lockUnavailable;

  /// No description provided for @problemZeroAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount other than zero.'**
  String get problemZeroAmount;

  /// No description provided for @problemAmountTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This amount is too large. Enter a smaller one.'**
  String get problemAmountTooLarge;

  /// No description provided for @problemSameAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose two different accounts.'**
  String get problemSameAccount;

  /// No description provided for @problemMissingReceiver.
  ///
  /// In en, this message translates to:
  /// **'Choose the receiving account and amount.'**
  String get problemMissingReceiver;

  /// No description provided for @problemTransferAmounts.
  ///
  /// In en, this message translates to:
  /// **'Check both amounts of this transfer.'**
  String get problemTransferAmounts;

  /// No description provided for @problemSplitMismatch.
  ///
  /// In en, this message translates to:
  /// **'The parts do not add up to the total. Change them or the total.'**
  String get problemSplitMismatch;

  /// No description provided for @problemMissingCategory.
  ///
  /// In en, this message translates to:
  /// **'Choose a category.'**
  String get problemMissingCategory;

  /// No description provided for @problemTextTooLong.
  ///
  /// In en, this message translates to:
  /// **'The text is too long. Shorten the payee, note or tags.'**
  String get problemTextTooLong;

  /// No description provided for @failureInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of up to 80 characters.'**
  String get failureInvalidName;

  /// No description provided for @failureCurrencyLocked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{The currency cannot change, because this account has 1 entry. Create a new account instead.} other{The currency cannot change, because this account has {count} entries. Create a new account instead.}}'**
  String failureCurrencyLocked(int count);

  /// No description provided for @failureDifferentCurrencies.
  ///
  /// In en, this message translates to:
  /// **'These two use different currencies. Choose one with the same currency.'**
  String get failureDifferentCurrencies;

  /// No description provided for @failureCategoryInUse.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 entry uses this category. Merge it into another category instead.} other{{count} entries use this category. Merge it into another category instead.}}'**
  String failureCategoryInUse(int count);

  /// No description provided for @failureCategoryLevel.
  ///
  /// In en, this message translates to:
  /// **'This would break the two category levels. Move or merge the subcategories first.'**
  String get failureCategoryLevel;

  /// No description provided for @failureBudgetExists.
  ///
  /// In en, this message translates to:
  /// **'This category already has a budget. Edit that one instead.'**
  String get failureBudgetExists;

  /// No description provided for @failureTotalTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The total would be too large to stay exact. Check the amount.'**
  String get failureTotalTooLarge;

  /// No description provided for @failureNotFound.
  ///
  /// In en, this message translates to:
  /// **'This entry no longer exists. Go back and refresh the list.'**
  String get failureNotFound;

  /// No description provided for @failureStorageFull.
  ///
  /// In en, this message translates to:
  /// **'Your device is out of storage, so nothing was saved. Free some space and try again.'**
  String get failureStorageFull;

  /// No description provided for @failureBackupUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This is not a Pennyleaf backup, or the file is damaged. Your data has not changed. Choose another file.'**
  String get failureBackupUnreadable;

  /// No description provided for @failureBackupPassword.
  ///
  /// In en, this message translates to:
  /// **'The password is wrong or the file was changed. Your data has not changed. Check the password and try again.'**
  String get failureBackupPassword;

  /// No description provided for @failureBackupTooNew.
  ///
  /// In en, this message translates to:
  /// **'A newer version of Pennyleaf made this backup. Update the app, then restore it.'**
  String get failureBackupTooNew;

  /// No description provided for @failureFileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file is empty or not a table. Choose a CSV file.'**
  String get failureFileUnreadable;

  /// No description provided for @failureCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Nothing was saved.'**
  String get failureCancelled;

  /// No description provided for @failureUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong and nothing was saved. Try again.'**
  String get failureUnexpected;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Know where your money goes'**
  String get welcomeTitle;

  /// No description provided for @welcomeText.
  ///
  /// In en, this message translates to:
  /// **'Everything stays on this device, encrypted. No account needed.'**
  String get welcomeText;

  /// No description provided for @welcomeCurrency.
  ///
  /// In en, this message translates to:
  /// **'Your main currency'**
  String get welcomeCurrency;

  /// No description provided for @welcomeStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get welcomeStart;

  /// No description provided for @welcomeSample.
  ///
  /// In en, this message translates to:
  /// **'Explore with sample data'**
  String get welcomeSample;

  /// No description provided for @welcomeRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore a backup'**
  String get welcomeRestore;

  /// No description provided for @sampleBanner.
  ///
  /// In en, this message translates to:
  /// **'You are looking at sample data. It starts over every day.'**
  String get sampleBanner;

  /// No description provided for @sampleLeave.
  ///
  /// In en, this message translates to:
  /// **'Use my own'**
  String get sampleLeave;

  /// No description provided for @demoBanner.
  ///
  /// In en, this message translates to:
  /// **'Web demo with sample data. App lock, reminders and sync work only in the phone app.'**
  String get demoBanner;

  /// No description provided for @recoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data cannot be opened'**
  String get recoveryTitle;

  /// No description provided for @recoveryKeyLost.
  ///
  /// In en, this message translates to:
  /// **'The key that protects your data is missing on this device. This happens after some system resets. Your files are still here, but they cannot be read without the key.'**
  String get recoveryKeyLost;

  /// No description provided for @recoveryUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The data file is damaged or cannot be read. Restarting the device sometimes helps.'**
  String get recoveryUnreadable;

  /// No description provided for @recoveryRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from a backup'**
  String get recoveryRestore;

  /// No description provided for @recoveryFresh.
  ///
  /// In en, this message translates to:
  /// **'Start with an empty app'**
  String get recoveryFresh;

  /// No description provided for @recoveryFreshTitle.
  ///
  /// In en, this message translates to:
  /// **'Start over?'**
  String get recoveryFreshTitle;

  /// No description provided for @recoveryFreshText.
  ///
  /// In en, this message translates to:
  /// **'The app starts empty. The unreadable files are kept on this device, but the app will not use them.'**
  String get recoveryFreshText;

  /// No description provided for @recoveryFreshAction.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get recoveryFreshAction;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navHome;

  /// No description provided for @navTransactions.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get navTransactions;

  /// No description provided for @navPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get navPlan;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @hideAmounts.
  ///
  /// In en, this message translates to:
  /// **'Hide amounts'**
  String get hideAmounts;

  /// No description provided for @showAmounts.
  ///
  /// In en, this message translates to:
  /// **'Show amounts'**
  String get showAmounts;

  /// No description provided for @addTransaction.
  ///
  /// In en, this message translates to:
  /// **'Add entry'**
  String get addTransaction;

  /// No description provided for @currencySearch.
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get currencySearch;

  /// No description provided for @restoreRunning.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get restoreRunning;

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Your data is restored.'**
  String get restoreDone;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat the password'**
  String get passwordRepeat;

  /// No description provided for @passwordTitle.
  ///
  /// In en, this message translates to:
  /// **'Password of this backup'**
  String get passwordTitle;

  /// No description provided for @passwordNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Protect the backup'**
  String get passwordNewTitle;

  /// No description provided for @passwordWarning.
  ///
  /// In en, this message translates to:
  /// **'Without this password nobody can open the backup, including you. It cannot be reset.'**
  String get passwordWarning;

  /// No description provided for @passwordEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the password.'**
  String get passwordEmpty;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get passwordTooShort;

  /// No description provided for @passwordMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords are different.'**
  String get passwordMismatch;

  /// No description provided for @passwordShow.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get passwordShow;

  /// No description provided for @passwordHide.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get passwordHide;

  /// No description provided for @exportSave.
  ///
  /// In en, this message translates to:
  /// **'Save to a file'**
  String get exportSave;

  /// No description provided for @exportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// No description provided for @exportRunning.
  ///
  /// In en, this message translates to:
  /// **'Preparing the file…'**
  String get exportRunning;

  /// No description provided for @exportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {name}'**
  String exportSaved(String name);

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'The file could not be written. Choose another place and try again.'**
  String get exportFailed;

  /// No description provided for @backupTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupTitle;

  /// No description provided for @backupText.
  ///
  /// In en, this message translates to:
  /// **'A backup is one encrypted file with everything in the app. Keep it somewhere other than this phone.'**
  String get backupText;

  /// No description provided for @backupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a backup'**
  String get backupCreate;

  /// No description provided for @restoreText.
  ///
  /// In en, this message translates to:
  /// **'Restoring replaces everything in the app with the content of the file.'**
  String get restoreText;

  /// No description provided for @restoreAction.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreAction;

  /// No description provided for @restoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace all current data?'**
  String get restoreConfirmTitle;

  /// No description provided for @restoreConfirmText.
  ///
  /// In en, this message translates to:
  /// **'Everything in the app now will be replaced by the backup. Create a backup of the current data first if you may need it.'**
  String get restoreConfirmText;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @less.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get less;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @amountSent.
  ///
  /// In en, this message translates to:
  /// **'You send'**
  String get amountSent;

  /// No description provided for @amountReceived.
  ///
  /// In en, this message translates to:
  /// **'They receive'**
  String get amountReceived;

  /// No description provided for @amountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not an amount'**
  String get amountInvalid;

  /// No description provided for @amountDivisionByZero.
  ///
  /// In en, this message translates to:
  /// **'Cannot divide by zero'**
  String get amountDivisionByZero;

  /// No description provided for @pasteFailed.
  ///
  /// In en, this message translates to:
  /// **'The copied text is not an amount.'**
  String get pasteFailed;

  /// No description provided for @keySeparator.
  ///
  /// In en, this message translates to:
  /// **'Decimal separator'**
  String get keySeparator;

  /// No description provided for @keyBackspace.
  ///
  /// In en, this message translates to:
  /// **'Delete last digit. Hold to clear.'**
  String get keyBackspace;

  /// No description provided for @keyDivide.
  ///
  /// In en, this message translates to:
  /// **'Divide'**
  String get keyDivide;

  /// No description provided for @keyMultiply.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get keyMultiply;

  /// No description provided for @keyMinus.
  ///
  /// In en, this message translates to:
  /// **'Minus'**
  String get keyMinus;

  /// No description provided for @keyPlus.
  ///
  /// In en, this message translates to:
  /// **'Plus'**
  String get keyPlus;

  /// No description provided for @kindExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get kindExpense;

  /// No description provided for @kindIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get kindIncome;

  /// No description provided for @kindTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get kindTransfer;

  /// No description provided for @kindAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Balance adjustment'**
  String get kindAdjustment;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @fromAccount.
  ///
  /// In en, this message translates to:
  /// **'From account'**
  String get fromAccount;

  /// No description provided for @toAccount.
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get toAccount;

  /// No description provided for @chooseAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose an account'**
  String get chooseAccount;

  /// No description provided for @chooseReceiver.
  ///
  /// In en, this message translates to:
  /// **'Where to?'**
  String get chooseReceiver;

  /// No description provided for @swapAccounts.
  ///
  /// In en, this message translates to:
  /// **'Swap accounts'**
  String get swapAccounts;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @chooseCategory.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get chooseCategory;

  /// No description provided for @split.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get split;

  /// No description provided for @splitTitle.
  ///
  /// In en, this message translates to:
  /// **'Split between categories'**
  String get splitTitle;

  /// No description provided for @splitNeedsAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter the total first.'**
  String get splitNeedsAmount;

  /// No description provided for @splitTotal.
  ///
  /// In en, this message translates to:
  /// **'Total: {amount}'**
  String splitTotal(String amount);

  /// No description provided for @splitAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a part'**
  String get splitAdd;

  /// No description provided for @splitRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove this part'**
  String get splitRemove;

  /// No description provided for @splitFillRest.
  ///
  /// In en, this message translates to:
  /// **'Put the rest here'**
  String get splitFillRest;

  /// No description provided for @splitRest.
  ///
  /// In en, this message translates to:
  /// **'Left to divide: {amount}'**
  String splitRest(String amount);

  /// No description provided for @splitComplete.
  ///
  /// In en, this message translates to:
  /// **'The parts match the total.'**
  String get splitComplete;

  /// No description provided for @payee.
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get payee;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @tagsHint.
  ///
  /// In en, this message translates to:
  /// **'Separate with commas'**
  String get tagsHint;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @refundHint.
  ///
  /// In en, this message translates to:
  /// **'Money came back, so it reduces spending.'**
  String get refundHint;

  /// No description provided for @incomeReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned income'**
  String get incomeReturned;

  /// No description provided for @incomeReturnedHint.
  ///
  /// In en, this message translates to:
  /// **'You paid it back, so it reduces income.'**
  String get incomeReturnedHint;

  /// No description provided for @editTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit entry'**
  String get editTransaction;

  /// No description provided for @transactionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get transactionDeleted;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardTitle;

  /// No description provided for @discardText.
  ///
  /// In en, this message translates to:
  /// **'What you entered will be lost.'**
  String get discardText;

  /// No description provided for @draftRestored.
  ///
  /// In en, this message translates to:
  /// **'Your unsaved entry is back.'**
  String get draftRestored;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here'**
  String get notFoundTitle;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @yearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly;

  /// No description provided for @everyDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Every day} other{Every {count} days}}'**
  String everyDays(int count);

  /// No description provided for @everyWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Every week} other{Every {count} weeks}}'**
  String everyWeeks(int count);

  /// No description provided for @everyMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Every month} other{Every {count} months}}'**
  String everyMonths(int count);

  /// No description provided for @everyYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Every year} other{Every {count} years}}'**
  String everyYears(int count);

  /// No description provided for @endNever.
  ///
  /// In en, this message translates to:
  /// **'No end'**
  String get endNever;

  /// No description provided for @endOnDate.
  ///
  /// In en, this message translates to:
  /// **'Until a date'**
  String get endOnDate;

  /// No description provided for @endUntil.
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String endUntil(String date);

  /// No description provided for @endAfterCount.
  ///
  /// In en, this message translates to:
  /// **'A number of times'**
  String get endAfterCount;

  /// No description provided for @times.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 time} other{{count} times}}'**
  String times(int count);

  /// No description provided for @ruleAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Add automatically'**
  String get ruleAutomatic;

  /// No description provided for @ruleAutomaticOn.
  ///
  /// In en, this message translates to:
  /// **'Entries appear on their date.'**
  String get ruleAutomaticOn;

  /// No description provided for @ruleAutomaticOff.
  ///
  /// In en, this message translates to:
  /// **'You confirm each entry first.'**
  String get ruleAutomaticOff;

  /// No description provided for @ruleNew.
  ///
  /// In en, this message translates to:
  /// **'New recurring entry'**
  String get ruleNew;

  /// No description provided for @ruleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit recurring entry'**
  String get ruleEdit;

  /// No description provided for @splitInto.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 category} other{{count} categories}}'**
  String splitInto(int count);

  /// No description provided for @accountDeletedName.
  ///
  /// In en, this message translates to:
  /// **'{name} (deleted)'**
  String accountDeletedName(String name);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search payee, note or tag'**
  String get searchHint;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filtersActive.
  ///
  /// In en, this message translates to:
  /// **'Filters, active'**
  String get filtersActive;

  /// No description provided for @filtersClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get filtersClear;

  /// No description provided for @filtersApply.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get filtersApply;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @any.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get any;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get dateRange;

  /// No description provided for @amountFrom.
  ///
  /// In en, this message translates to:
  /// **'Amount from'**
  String get amountFrom;

  /// No description provided for @amountTo.
  ///
  /// In en, this message translates to:
  /// **'Amount to'**
  String get amountTo;

  /// No description provided for @transactionsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No entries yet'**
  String get transactionsEmptyTitle;

  /// No description provided for @transactionsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add your first expense. It takes a few seconds.'**
  String get transactionsEmptyText;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get searchEmptyTitle;

  /// No description provided for @searchEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Try other words or fewer filters.'**
  String get searchEmptyText;

  /// No description provided for @loadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'This could not be loaded'**
  String get loadFailedTitle;

  /// No description provided for @loadFailedText.
  ///
  /// In en, this message translates to:
  /// **'Your data is safe. Go back and open this screen again.'**
  String get loadFailedText;

  /// No description provided for @totalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total balance'**
  String get totalBalance;

  /// No description provided for @addRateForTotal.
  ///
  /// In en, this message translates to:
  /// **'Add exchange rates to see one total in {currency}'**
  String addRateForTotal(String currency);

  /// No description provided for @spending.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get spending;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @draftWaiting.
  ///
  /// In en, this message translates to:
  /// **'You have an unsaved entry.'**
  String get draftWaiting;

  /// No description provided for @waitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you'**
  String get waitingTitle;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @accountAdd.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get accountAdd;

  /// No description provided for @accountEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get accountEdit;

  /// No description provided for @accountsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Where is your money?'**
  String get accountsEmptyTitle;

  /// No description provided for @accountsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add your first account: a card, cash or savings.'**
  String get accountsEmptyText;

  /// No description provided for @accountCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get accountCash;

  /// No description provided for @accountCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get accountCard;

  /// No description provided for @accountSavings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get accountSavings;

  /// No description provided for @accountCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get accountCredit;

  /// No description provided for @accountNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No entries on this account yet.'**
  String get accountNoEntries;

  /// No description provided for @reorder.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder'**
  String get reorder;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Move out of the archive'**
  String get unarchive;

  /// No description provided for @archived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archived;

  /// No description provided for @adjustBalance.
  ///
  /// In en, this message translates to:
  /// **'Correct the balance'**
  String get adjustBalance;

  /// No description provided for @adjustBalanceText.
  ///
  /// In en, this message translates to:
  /// **'Enter how much is really there. The difference is added as a visible entry.'**
  String get adjustBalanceText;

  /// No description provided for @adjustBalanceField.
  ///
  /// In en, this message translates to:
  /// **'Real balance'**
  String get adjustBalanceField;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String accountDeleteTitle(String name);

  /// No description provided for @accountDeleteEmpty.
  ///
  /// In en, this message translates to:
  /// **'This account has no entries.'**
  String get accountDeleteEmpty;

  /// No description provided for @accountDeleteText.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{It has 1 entry. What should happen to it?} other{It has {count} entries. What should happen to them?}}'**
  String accountDeleteText(int count);

  /// No description provided for @accountDeleteMove.
  ///
  /// In en, this message translates to:
  /// **'Move them to another account'**
  String get accountDeleteMove;

  /// No description provided for @accountDeleteMoveText.
  ///
  /// In en, this message translates to:
  /// **'The balance and recurring entries move with them.'**
  String get accountDeleteMoveText;

  /// No description provided for @accountDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete them too'**
  String get accountDeleteAll;

  /// No description provided for @accountDeleteAllText.
  ///
  /// In en, this message translates to:
  /// **'Its recurring entries are deleted as well. Balances of your other accounts stay the same.'**
  String get accountDeleteAllText;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @openingBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get openingBalance;

  /// No description provided for @openingBalanceHint.
  ///
  /// In en, this message translates to:
  /// **'How much was there before your first entry.'**
  String get openingBalanceHint;

  /// No description provided for @openingBalanceCredit.
  ///
  /// In en, this message translates to:
  /// **'Enter debt as a negative amount, such as -500.'**
  String get openingBalanceCredit;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @colorNumber.
  ///
  /// In en, this message translates to:
  /// **'Color {number}'**
  String colorNumber(String number);

  /// No description provided for @iconNumber.
  ///
  /// In en, this message translates to:
  /// **'Icon {number}'**
  String iconNumber(String number);

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @categoryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get categoryAdd;

  /// No description provided for @categoryEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get categoryEdit;

  /// No description provided for @categoriesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No categories'**
  String get categoriesEmptyTitle;

  /// No description provided for @categoriesEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add one to sort your entries.'**
  String get categoriesEmptyText;

  /// No description provided for @categoryParent.
  ///
  /// In en, this message translates to:
  /// **'Part of'**
  String get categoryParent;

  /// No description provided for @categoryNoParent.
  ///
  /// In en, this message translates to:
  /// **'Nothing, it is a main category'**
  String get categoryNoParent;

  /// No description provided for @categoryMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge into another'**
  String get categoryMerge;

  /// No description provided for @categoryMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge categories?'**
  String get categoryMergeTitle;

  /// No description provided for @categoryMergeText.
  ///
  /// In en, this message translates to:
  /// **'Entries, recurring entries, subcategories and the budget of “{from}” move to “{to}”. This cannot be undone.'**
  String categoryMergeText(String from, String to);

  /// No description provided for @categoryDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String categoryDeleteTitle(String name);

  /// No description provided for @categoryDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Its budget is deleted too. If entries use this category, you choose where they go.'**
  String get categoryDeleteText;

  /// No description provided for @budgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get budgets;

  /// No description provided for @budgetAdd.
  ///
  /// In en, this message translates to:
  /// **'Add budget'**
  String get budgetAdd;

  /// No description provided for @budgetEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit budget'**
  String get budgetEdit;

  /// No description provided for @budgetEditNamed.
  ///
  /// In en, this message translates to:
  /// **'Edit budget {name}'**
  String budgetEditNamed(String name);

  /// No description provided for @budgetOverall.
  ///
  /// In en, this message translates to:
  /// **'All spending'**
  String get budgetOverall;

  /// No description provided for @budgetForCategory.
  ///
  /// In en, this message translates to:
  /// **'One category'**
  String get budgetForCategory;

  /// No description provided for @budgetLimit.
  ///
  /// In en, this message translates to:
  /// **'Limit per month'**
  String get budgetLimit;

  /// No description provided for @budgetLimitInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount above zero.'**
  String get budgetLimitInvalid;

  /// No description provided for @budgetLimitHint.
  ///
  /// In en, this message translates to:
  /// **'The new limit applies from this month. Earlier months keep theirs.'**
  String get budgetLimitHint;

  /// No description provided for @budgetRollover.
  ///
  /// In en, this message translates to:
  /// **'Carry over the difference'**
  String get budgetRollover;

  /// No description provided for @budgetRolloverText.
  ///
  /// In en, this message translates to:
  /// **'What you do not spend is added to the next month. Overspending is taken from it.'**
  String get budgetRolloverText;

  /// No description provided for @budgetDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete budget'**
  String get budgetDelete;

  /// No description provided for @budgetDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this budget?'**
  String get budgetDeleteTitle;

  /// No description provided for @budgetDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Your entries stay. The limits of earlier months are deleted too.'**
  String get budgetDeleteText;

  /// No description provided for @budgetsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No budgets yet'**
  String get budgetsEmptyTitle;

  /// No description provided for @budgetsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly limit and see early whether you are on track.'**
  String get budgetsEmptyText;

  /// No description provided for @budgetsEmptyPast.
  ///
  /// In en, this message translates to:
  /// **'There was no budget in this month.'**
  String get budgetsEmptyPast;

  /// No description provided for @budgetLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String budgetLeft(String amount);

  /// No description provided for @budgetOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String budgetOver(String amount);

  /// No description provided for @budgetOf.
  ///
  /// In en, this message translates to:
  /// **'{spent} of {limit}'**
  String budgetOf(String spent, String limit);

  /// No description provided for @budgetPace.
  ///
  /// In en, this message translates to:
  /// **'At this pace: {amount}'**
  String budgetPace(String amount);

  /// No description provided for @budgetCarried.
  ///
  /// In en, this message translates to:
  /// **'From earlier months: {amount}'**
  String budgetCarried(String amount);

  /// No description provided for @budgetUnconverted.
  ///
  /// In en, this message translates to:
  /// **'Not included, no exchange rate: {amount}'**
  String budgetUnconverted(String amount);

  /// No description provided for @periodPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get periodPrevious;

  /// No description provided for @periodNext.
  ///
  /// In en, this message translates to:
  /// **'Next period'**
  String get periodNext;

  /// No description provided for @recurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get recurring;

  /// No description provided for @rulesTitle.
  ///
  /// In en, this message translates to:
  /// **'All recurring entries'**
  String get rulesTitle;

  /// No description provided for @rulesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing repeats yet'**
  String get rulesEmptyTitle;

  /// No description provided for @rulesEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add rent, salary or subscriptions once and stop typing them.'**
  String get rulesEmptyText;

  /// No description provided for @ruleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add recurring entry'**
  String get ruleAdd;

  /// No description provided for @ruleModeAutomatic.
  ///
  /// In en, this message translates to:
  /// **'automatic'**
  String get ruleModeAutomatic;

  /// No description provided for @ruleModeAsk.
  ///
  /// In en, this message translates to:
  /// **'asks first'**
  String get ruleModeAsk;

  /// No description provided for @ruleDeleteNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String ruleDeleteNamed(String name);

  /// No description provided for @ruleDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this recurring entry?'**
  String get ruleDeleteTitle;

  /// No description provided for @ruleDeleteText.
  ///
  /// In en, this message translates to:
  /// **'Entries it already created stay.'**
  String get ruleDeleteText;

  /// No description provided for @ruleDeleteFuture.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Past entries stay. 1 entry is dated in the future. Delete it too?} other{Past entries stay. {count} entries are dated in the future. Delete them too?}}'**
  String ruleDeleteFuture(int count);

  /// No description provided for @ruleDeleteKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep them'**
  String get ruleDeleteKeep;

  /// No description provided for @ruleDeleteWithFuture.
  ///
  /// In en, this message translates to:
  /// **'Delete them too'**
  String get ruleDeleteWithFuture;

  /// No description provided for @upcomingTitle.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get upcomingTitle;

  /// No description provided for @occurrenceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add it'**
  String get occurrenceConfirm;

  /// No description provided for @occurrenceSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get occurrenceSkip;

  /// No description provided for @editOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Edit only this one'**
  String get editOccurrence;

  /// No description provided for @editRule.
  ///
  /// In en, this message translates to:
  /// **'Edit the whole rule'**
  String get editRule;

  /// No description provided for @editRuleHint.
  ///
  /// In en, this message translates to:
  /// **'Past entries do not change.'**
  String get editRuleHint;

  /// No description provided for @spanMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get spanMonth;

  /// No description provided for @spanQuarter.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get spanQuarter;

  /// No description provided for @spanYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get spanYear;

  /// No description provided for @period.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get period;

  /// No description provided for @reportFlow.
  ///
  /// In en, this message translates to:
  /// **'Income and spending'**
  String get reportFlow;

  /// No description provided for @reportBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get reportBalance;

  /// No description provided for @reportEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to report yet'**
  String get reportEmptyTitle;

  /// No description provided for @reportEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Reports appear after your first entries.'**
  String get reportEmptyText;

  /// No description provided for @reportEmptyPeriod.
  ///
  /// In en, this message translates to:
  /// **'No income or spending in this period.'**
  String get reportEmptyPeriod;

  /// No description provided for @reportMissingRate.
  ///
  /// In en, this message translates to:
  /// **'An exchange rate is missing, so each currency is shown separately. Add rates'**
  String get reportMissingRate;

  /// No description provided for @otherCategories.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Other ({count} categories)}}'**
  String otherCategories(int count);

  /// No description provided for @sliceRefunds.
  ///
  /// In en, this message translates to:
  /// **'More came back than was spent'**
  String get sliceRefunds;

  /// No description provided for @sliceEven.
  ///
  /// In en, this message translates to:
  /// **'Refunds equal the spending'**
  String get sliceEven;

  /// No description provided for @compareSame.
  ///
  /// In en, this message translates to:
  /// **'Same as the previous period'**
  String get compareSame;

  /// No description provided for @compareMore.
  ///
  /// In en, this message translates to:
  /// **'{percent} more than the previous period'**
  String compareMore(String percent);

  /// No description provided for @compareLess.
  ///
  /// In en, this message translates to:
  /// **'{percent} less than the previous period'**
  String compareLess(String percent);

  /// No description provided for @compareNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to compare with in the previous period'**
  String get compareNothing;

  /// No description provided for @donutSummary.
  ///
  /// In en, this message translates to:
  /// **'{title}: {total}. {parts}'**
  String donutSummary(String title, String total, String parts);

  /// No description provided for @donutEmpty.
  ///
  /// In en, this message translates to:
  /// **'{title}: nothing in this period'**
  String donutEmpty(String title);

  /// No description provided for @flowSemantics.
  ///
  /// In en, this message translates to:
  /// **'{period}: income {income}, spending {spending}'**
  String flowSemantics(String period, String income, String spending);

  /// No description provided for @balanceSemantics.
  ///
  /// In en, this message translates to:
  /// **'{date}: {amount}'**
  String balanceSemantics(String date, String amount);

  /// No description provided for @showTable.
  ///
  /// In en, this message translates to:
  /// **'Show as a table'**
  String get showTable;

  /// No description provided for @rates.
  ///
  /// In en, this message translates to:
  /// **'Exchange rates'**
  String get rates;

  /// No description provided for @rateAdd.
  ///
  /// In en, this message translates to:
  /// **'Add rate'**
  String get rateAdd;

  /// No description provided for @ratesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No exchange rates'**
  String get ratesEmptyTitle;

  /// No description provided for @ratesEmptyText.
  ///
  /// In en, this message translates to:
  /// **'Add a rate to see all currencies in one total. The app never looks rates up.'**
  String get ratesEmptyText;

  /// No description provided for @rateLine.
  ///
  /// In en, this message translates to:
  /// **'1 {from} = {rate} {to}'**
  String rateLine(String from, String rate, String to);

  /// No description provided for @rateSince.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String rateSince(String date);

  /// No description provided for @rateFrom.
  ///
  /// In en, this message translates to:
  /// **'Valid from'**
  String get rateFrom;

  /// No description provided for @rateValue.
  ///
  /// In en, this message translates to:
  /// **'1 {from} in {to}'**
  String rateValue(String from, String to);

  /// No description provided for @rateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a rate above zero, such as 41.25.'**
  String get rateInvalid;

  /// No description provided for @rateSameCurrency.
  ///
  /// In en, this message translates to:
  /// **'Choose a currency other than your main one.'**
  String get rateSameCurrency;

  /// No description provided for @rateDeleted.
  ///
  /// In en, this message translates to:
  /// **'Rate deleted'**
  String get rateDeleted;

  /// No description provided for @settingsMoney.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get settingsMoney;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacy;

  /// No description provided for @settingsReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get settingsData;

  /// No description provided for @settingsLook.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsLook;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @baseCurrency.
  ///
  /// In en, this message translates to:
  /// **'Main currency'**
  String get baseCurrency;

  /// No description provided for @monthStart.
  ///
  /// In en, this message translates to:
  /// **'Start of the month'**
  String get monthStart;

  /// No description provided for @monthStartDay.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String monthStartDay(String day);

  /// No description provided for @monthStartText.
  ///
  /// In en, this message translates to:
  /// **'Budgets and reports count from this day, for example your payday.'**
  String get monthStartText;

  /// No description provided for @hideAmountsText.
  ///
  /// In en, this message translates to:
  /// **'Amounts are masked until you show them again.'**
  String get hideAmountsText;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLock;

  /// No description provided for @appLockText.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint, face or the device PIN'**
  String get appLockText;

  /// No description provided for @lockAtOnce.
  ///
  /// In en, this message translates to:
  /// **'At once'**
  String get lockAtOnce;

  /// No description provided for @lockAfterMinute.
  ///
  /// In en, this message translates to:
  /// **'After 1 minute'**
  String get lockAfterMinute;

  /// No description provided for @lockAfterFive.
  ///
  /// In en, this message translates to:
  /// **'After 5 minutes'**
  String get lockAfterFive;

  /// No description provided for @remindRecurring.
  ///
  /// In en, this message translates to:
  /// **'Upcoming recurring entries'**
  String get remindRecurring;

  /// No description provided for @remindBudgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets at 80% and 100%'**
  String get remindBudgets;

  /// No description provided for @remindersDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off for Pennyleaf. Allow them in the system settings, then turn this on.'**
  String get remindersDenied;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export to CSV'**
  String get exportCsv;

  /// No description provided for @exportCsvText.
  ///
  /// In en, this message translates to:
  /// **'A table for spreadsheet programs. It is not encrypted.'**
  String get exportCsvText;

  /// No description provided for @importCsv.
  ///
  /// In en, this message translates to:
  /// **'Import from CSV'**
  String get importCsv;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @sampleSafe.
  ///
  /// In en, this message translates to:
  /// **'Your own data stays separate.'**
  String get sampleSafe;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get licenses;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Bring your history with you'**
  String get importTitle;

  /// No description provided for @importText.
  ///
  /// In en, this message translates to:
  /// **'Choose a CSV file from your bank or another app. You see everything before it is saved.'**
  String get importText;

  /// No description provided for @importChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get importChoose;

  /// No description provided for @importRunning.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importRunning;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 entry imported} other{{count} entries imported}}'**
  String importDone(int count);

  /// No description provided for @importDoneText.
  ///
  /// In en, this message translates to:
  /// **'They are in your list now.'**
  String get importDoneText;

  /// No description provided for @importOwnFile.
  ///
  /// In en, this message translates to:
  /// **'This file was made by Pennyleaf, so no settings are needed.'**
  String get importOwnFile;

  /// No description provided for @importMapping.
  ///
  /// In en, this message translates to:
  /// **'What is in each column?'**
  String get importMapping;

  /// No description provided for @importAccount.
  ///
  /// In en, this message translates to:
  /// **'Account for rows without one'**
  String get importAccount;

  /// No description provided for @importColumn.
  ///
  /// In en, this message translates to:
  /// **'Column {number}'**
  String importColumn(String number);

  /// No description provided for @importNoColumn.
  ///
  /// In en, this message translates to:
  /// **'Not in the file'**
  String get importNoColumn;

  /// No description provided for @importDateOrder.
  ///
  /// In en, this message translates to:
  /// **'How are dates written?'**
  String get importDateOrder;

  /// No description provided for @dateOrderYmd.
  ///
  /// In en, this message translates to:
  /// **'Year, month, day'**
  String get dateOrderYmd;

  /// No description provided for @dateOrderDmy.
  ///
  /// In en, this message translates to:
  /// **'Day, month, year'**
  String get dateOrderDmy;

  /// No description provided for @dateOrderMdy.
  ///
  /// In en, this message translates to:
  /// **'Month, day, year'**
  String get dateOrderMdy;

  /// No description provided for @importHeader.
  ///
  /// In en, this message translates to:
  /// **'The first row contains names'**
  String get importHeader;

  /// No description provided for @importDecimalComma.
  ///
  /// In en, this message translates to:
  /// **'Comma before decimals'**
  String get importDecimalComma;

  /// No description provided for @importPositiveSpending.
  ///
  /// In en, this message translates to:
  /// **'Positive amounts are spending'**
  String get importPositiveSpending;

  /// No description provided for @importEncoding.
  ///
  /// In en, this message translates to:
  /// **'Text encoding'**
  String get importEncoding;

  /// No description provided for @importEncodingAuto.
  ///
  /// In en, this message translates to:
  /// **'Detect automatically'**
  String get importEncodingAuto;

  /// No description provided for @importNeedsDateOrder.
  ///
  /// In en, this message translates to:
  /// **'Dates in this file can be read in more than one way. Choose the right order above.'**
  String get importNeedsDateOrder;

  /// No description provided for @importNeedsColumns.
  ///
  /// In en, this message translates to:
  /// **'Choose the columns with the date and the amount.'**
  String get importNeedsColumns;

  /// No description provided for @importPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get importPreview;

  /// No description provided for @importNewEntries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new entries} one{1 new entry} other{{count} new entries}}'**
  String importNewEntries(int count);

  /// No description provided for @importNewAccounts.
  ///
  /// In en, this message translates to:
  /// **'New accounts: {names}'**
  String importNewAccounts(String names);

  /// No description provided for @importNewAccountsText.
  ///
  /// In en, this message translates to:
  /// **'They start at zero. Set their opening balance later to get the right total.'**
  String get importNewAccountsText;

  /// No description provided for @importNewCategories.
  ///
  /// In en, this message translates to:
  /// **'New categories: {names}'**
  String importNewCategories(String names);

  /// No description provided for @importDuplicates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Import 1 duplicate too} other{Import {count} duplicates too}}'**
  String importDuplicates(int count);

  /// No description provided for @importDuplicatesText.
  ///
  /// In en, this message translates to:
  /// **'The same date, amount, account and payee are already in the app.'**
  String get importDuplicatesText;

  /// No description provided for @importProblems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 row cannot be imported:} other{{count} rows cannot be imported:}}'**
  String importProblems(int count);

  /// No description provided for @importProblemLine.
  ///
  /// In en, this message translates to:
  /// **'Line {line}: {problem}'**
  String importProblemLine(String line, String problem);

  /// No description provided for @importProblemsMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{and {count} more}}'**
  String importProblemsMore(int count);

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to import} one{Import 1 entry} other{Import {count} entries}}'**
  String importAction(int count);

  /// No description provided for @csvBadDate.
  ///
  /// In en, this message translates to:
  /// **'the date is not readable'**
  String get csvBadDate;

  /// No description provided for @csvBadAmount.
  ///
  /// In en, this message translates to:
  /// **'the amount is not readable'**
  String get csvBadAmount;

  /// No description provided for @csvZeroAmount.
  ///
  /// In en, this message translates to:
  /// **'the amount is zero'**
  String get csvZeroAmount;

  /// No description provided for @csvBadCurrency.
  ///
  /// In en, this message translates to:
  /// **'the currency code is unknown'**
  String get csvBadCurrency;

  /// No description provided for @csvCurrencyMismatch.
  ///
  /// In en, this message translates to:
  /// **'the account uses another currency'**
  String get csvCurrencyMismatch;

  /// No description provided for @csvIncomplete.
  ///
  /// In en, this message translates to:
  /// **'something is missing'**
  String get csvIncomplete;

  /// No description provided for @csvTextTooLong.
  ///
  /// In en, this message translates to:
  /// **'a text is too long'**
  String get csvTextTooLong;

  /// No description provided for @remindTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{A recurring entry is due today} other{{count} recurring entries are due today}}'**
  String remindTitle(int count);

  /// No description provided for @remindPrivate.
  ///
  /// In en, this message translates to:
  /// **'Open Pennyleaf to see it.'**
  String get remindPrivate;

  /// No description provided for @remindBudgetPrivate.
  ///
  /// In en, this message translates to:
  /// **'A budget'**
  String get remindBudgetPrivate;

  /// No description provided for @remindBudgetNear.
  ///
  /// In en, this message translates to:
  /// **'80% of the budget is used.'**
  String get remindBudgetNear;

  /// No description provided for @remindBudgetOver.
  ///
  /// In en, this message translates to:
  /// **'The budget is used up.'**
  String get remindBudgetOver;

  /// No description provided for @sync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get sync;

  /// No description provided for @syncIntro.
  ///
  /// In en, this message translates to:
  /// **'An account keeps your own devices in step. The server stores your entries, but they are not end-to-end encrypted.'**
  String get syncIntro;

  /// No description provided for @syncFirst.
  ///
  /// In en, this message translates to:
  /// **'Fetching your data…'**
  String get syncFirst;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUp;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotPassword;

  /// No description provided for @resetSent.
  ///
  /// In en, this message translates to:
  /// **'If there is an account for this address, an email with a link is on its way.'**
  String get resetSent;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @accountConfirmEmail.
  ///
  /// In en, this message translates to:
  /// **'Open the link in the email we sent you, then sign in.'**
  String get accountConfirmEmail;

  /// No description provided for @accountWrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'The email or password is wrong.'**
  String get accountWrongCredentials;

  /// No description provided for @accountEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'There is an account for this address already. Sign in instead.'**
  String get accountEmailTaken;

  /// No description provided for @accountWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a different password with at least 8 characters.'**
  String get accountWeakPassword;

  /// No description provided for @accountInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get accountInvalidEmail;

  /// No description provided for @accountNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirm your address with the link in the email first.'**
  String get accountNotConfirmed;

  /// No description provided for @accountTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes.'**
  String get accountTooMany;

  /// No description provided for @accountOffline.
  ///
  /// In en, this message translates to:
  /// **'There is no connection to the server. Try again when you are online.'**
  String get accountOffline;

  /// No description provided for @accountFailed.
  ///
  /// In en, this message translates to:
  /// **'The server could not do this. Try again later.'**
  String get accountFailed;

  /// No description provided for @syncRunning.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncRunning;

  /// No description provided for @syncUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Everything is synced'**
  String get syncUpToDate;

  /// No description provided for @syncWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 change waits to be sent} other{{count} changes wait to be sent}}'**
  String syncWaiting(int count);

  /// No description provided for @syncRefused.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{The server refused 1 change. It stays on this device. Edit the entry to try again.} other{The server refused {count} changes. They stay on this device. Edit the entries to try again.}}'**
  String syncRefused(int count);

  /// No description provided for @syncLast.
  ///
  /// In en, this message translates to:
  /// **'Last synced {time}'**
  String syncLast(String time);

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Your changes are safe and will be sent later.'**
  String get syncOffline;

  /// No description provided for @syncSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Sign in again to continue syncing.'**
  String get syncSignedOut;

  /// No description provided for @syncUpdateApp.
  ///
  /// In en, this message translates to:
  /// **'Update the app to continue syncing. Another device already uses a newer version.'**
  String get syncUpdateApp;

  /// No description provided for @syncUpdateServer.
  ///
  /// In en, this message translates to:
  /// **'The server has to be updated before this version can sync.'**
  String get syncUpdateServer;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync did not finish. It will be tried again.'**
  String get syncFailed;

  /// No description provided for @copyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy the data of this device into the account?'**
  String get copyTitle;

  /// No description provided for @copyText.
  ///
  /// In en, this message translates to:
  /// **'Your accounts and entries stay on this device as well. Nothing in the account is replaced.'**
  String get copyText;

  /// No description provided for @copyAction.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyAction;

  /// No description provided for @copyNotDone.
  ///
  /// In en, this message translates to:
  /// **'Nothing was copied.'**
  String get copyNotDone;

  /// No description provided for @copyDone.
  ///
  /// In en, this message translates to:
  /// **'The data of this device is in your account now.'**
  String get copyDone;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutTitle;

  /// No description provided for @signOutText.
  ///
  /// In en, this message translates to:
  /// **'Do you want to keep the data of this account on this device? It opens again when you sign in.'**
  String get signOutText;

  /// No description provided for @signOutUnsynced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 change has not been sent yet. It is lost if you remove the data.} other{{count} changes have not been sent yet. They are lost if you remove the data.}}'**
  String signOutUnsynced(int count);

  /// No description provided for @signOutKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get signOutKeep;

  /// No description provided for @signOutRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get signOutRemove;

  /// No description provided for @accountDeletion.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDeletion;

  /// No description provided for @accountDeletionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get accountDeletionTitle;

  /// No description provided for @accountDeletionText.
  ///
  /// In en, this message translates to:
  /// **'The server deletes your account and all of its data, and this device removes its copy. This cannot be undone. Create a backup first if you want to keep the data.'**
  String get accountDeletionText;

  /// No description provided for @conflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get conflicts;

  /// No description provided for @conflictsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No conflicts} one{1 version was replaced} other{{count} versions were replaced}}'**
  String conflictsCount(int count);

  /// No description provided for @conflictsText.
  ///
  /// In en, this message translates to:
  /// **'These versions lost, because another device changed the same thing. Nothing here is counted until you restore it.'**
  String get conflictsText;

  /// No description provided for @conflictsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No conflicts'**
  String get conflictsEmptyTitle;

  /// No description provided for @conflictsEmptyText.
  ///
  /// In en, this message translates to:
  /// **'When two devices change the same entry, the version that lost appears here.'**
  String get conflictsEmptyText;

  /// No description provided for @conflictReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced by another device'**
  String get conflictReplaced;

  /// No description provided for @conflictDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted on another device'**
  String get conflictDeleted;

  /// No description provided for @conflictRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore this version'**
  String get conflictRestore;

  /// No description provided for @conflictDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get conflictDismiss;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'uk'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
