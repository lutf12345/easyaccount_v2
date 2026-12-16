import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ms.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ms')
  ];

  /// App name shown in the title bar and task switcher. Do not translate.
  ///
  /// In en, this message translates to:
  /// **'EazyAccounting'**
  String get appTitle;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// Greeting on the dashboard header.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String greeting(String name);

  /// No description provided for @transactionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No transactions} =1{1 transaction} other{{count} transactions}}'**
  String transactionCount(int count);

  /// A money amount formatted in Malaysian Ringgit for the current locale.
  ///
  /// In en, this message translates to:
  /// **'{value}'**
  String amount(double value);

  /// No description provided for @lastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {date}'**
  String lastUpdated(DateTime date);

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @actionOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get actionOk;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorTitle;

  /// No description provided for @sessionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpiredTitle;

  /// No description provided for @sessionExpiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please log in again.'**
  String get sessionExpiredMessage;

  /// No description provided for @chartOfAccountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Chart of Accounts'**
  String get chartOfAccountsTitle;

  /// No description provided for @navAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get navAccounts;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to manage your company\'s books.'**
  String get loginSubtitle;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerTitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Register first, then set up your company.'**
  String get registerSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPasswordLabel;

  /// No description provided for @fullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullNameLabel;

  /// No description provided for @actionLogin.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get actionLogin;

  /// No description provided for @actionRegister.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get actionRegister;

  /// No description provided for @actionLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get actionLogout;

  /// No description provided for @noAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccountPrompt;

  /// No description provided for @actionSignUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get actionSignUp;

  /// No description provided for @haveAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccountPrompt;

  /// No description provided for @checkEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email'**
  String get checkEmailTitle;

  /// No description provided for @checkEmailMessage.
  ///
  /// In en, this message translates to:
  /// **'We sent a confirmation link to {email}. Open it, then log in.'**
  String checkEmailMessage(String email);

  /// No description provided for @validationRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get validationRequired;

  /// No description provided for @validationEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get validationEmail;

  /// No description provided for @validationPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters'**
  String get validationPasswordLength;

  /// No description provided for @validationPasswordMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get validationPasswordMatch;

  /// No description provided for @validationAccountCode.
  ///
  /// In en, this message translates to:
  /// **'Use 1–20 letters, digits, dots or dashes'**
  String get validationAccountCode;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorEmailNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your email before logging in.'**
  String get errorEmailNotConfirmed;

  /// No description provided for @errorEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists.'**
  String get errorEmailTaken;

  /// No description provided for @errorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'This password is too weak. Try a longer one.'**
  String get errorWeakPassword;

  /// No description provided for @errorTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment and try again.'**
  String get errorTooManyAttempts;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check your connection.'**
  String get errorNetwork;

  /// No description provided for @errorNoPermission.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to do this.'**
  String get errorNoPermission;

  /// No description provided for @errorAlreadyHasCompany.
  ///
  /// In en, this message translates to:
  /// **'Your account already has a company.'**
  String get errorAlreadyHasCompany;

  /// No description provided for @errorAccountCodeTaken.
  ///
  /// In en, this message translates to:
  /// **'Another account already uses this code.'**
  String get errorAccountCodeTaken;

  /// No description provided for @errorAccountInUse.
  ///
  /// In en, this message translates to:
  /// **'This account is used in journal entries. Deactivate it instead.'**
  String get errorAccountInUse;

  /// No description provided for @companySetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your company'**
  String get companySetupTitle;

  /// No description provided for @companySetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ll create a standard chart of accounts that you can edit later.'**
  String get companySetupSubtitle;

  /// No description provided for @companyNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Company name'**
  String get companyNameLabel;

  /// No description provided for @registrationNoLabel.
  ///
  /// In en, this message translates to:
  /// **'Registration no.'**
  String get registrationNoLabel;

  /// No description provided for @fiscalYearStartLabel.
  ///
  /// In en, this message translates to:
  /// **'Financial year starts in'**
  String get fiscalYearStartLabel;

  /// No description provided for @actionCreateCompany.
  ///
  /// In en, this message translates to:
  /// **'Create company'**
  String get actionCreateCompany;

  /// No description provided for @companyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your company.'**
  String get companyLoadFailed;

  /// No description provided for @accountTypeAsset.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get accountTypeAsset;

  /// No description provided for @accountTypeLiability.
  ///
  /// In en, this message translates to:
  /// **'Liabilities'**
  String get accountTypeLiability;

  /// No description provided for @accountTypeEquity.
  ///
  /// In en, this message translates to:
  /// **'Equity'**
  String get accountTypeEquity;

  /// No description provided for @accountTypeRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get accountTypeRevenue;

  /// No description provided for @accountTypeExpense.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get accountTypeExpense;

  /// No description provided for @balanceDebit.
  ///
  /// In en, this message translates to:
  /// **'Debit'**
  String get balanceDebit;

  /// No description provided for @balanceCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get balanceCredit;

  /// No description provided for @contraLabel.
  ///
  /// In en, this message translates to:
  /// **'Contra'**
  String get contraLabel;

  /// No description provided for @contraAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'Contra account'**
  String get contraAccountLabel;

  /// No description provided for @normalBalanceHint.
  ///
  /// In en, this message translates to:
  /// **'Normal balance: {side}'**
  String normalBalanceHint(String side);

  /// No description provided for @inactiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactiveLabel;

  /// No description provided for @showInactiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Show inactive'**
  String get showInactiveLabel;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get noResults;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHint;

  /// No description provided for @searchAccountsHint.
  ///
  /// In en, this message translates to:
  /// **'Search code or name'**
  String get searchAccountsHint;

  /// No description provided for @accountCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get accountCodeLabel;

  /// No description provided for @accountNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountNameLabel;

  /// No description provided for @accountTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get accountTypeLabel;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @activeLabel.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeLabel;

  /// No description provided for @addAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get addAccountTitle;

  /// No description provided for @editAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get editAccountTitle;

  /// No description provided for @actionAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get actionAddAccount;

  /// No description provided for @actionDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get actionDeactivate;

  /// No description provided for @actionActivate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get actionActivate;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete {code} {name}? This can\'t be undone.'**
  String deleteAccountMessage(String code, String name);

  /// No description provided for @accountSaved.
  ///
  /// In en, this message translates to:
  /// **'Account saved'**
  String get accountSaved;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get accountDeleted;

  /// No description provided for @noAccountsFound.
  ///
  /// In en, this message translates to:
  /// **'No accounts match your search.'**
  String get noAccountsFound;

  /// No description provided for @accountCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String accountCount(int count);

  /// No description provided for @roleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get roleLabel;

  /// No description provided for @roleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get roleOwner;

  /// No description provided for @roleAccountant.
  ///
  /// In en, this message translates to:
  /// **'Accountant'**
  String get roleAccountant;

  /// No description provided for @roleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get roleViewer;

  /// No description provided for @companyLabel.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get companyLabel;

  /// No description provided for @viewOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'You have view-only access.'**
  String get viewOnlyNotice;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Device default'**
  String get languageSystem;

  /// Language name in its own language. Do not translate.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Language name in its own language. Do not translate.
  ///
  /// In en, this message translates to:
  /// **'Bahasa Melayu'**
  String get languageMalay;

  /// No description provided for @journalTitle.
  ///
  /// In en, this message translates to:
  /// **'General Journal'**
  String get journalTitle;

  /// No description provided for @navJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get navJournal;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts'**
  String get filterDrafts;

  /// No description provided for @filterPosted.
  ///
  /// In en, this message translates to:
  /// **'Posted'**
  String get filterPosted;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @entryTypeGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get entryTypeGeneral;

  /// No description provided for @entryTypeAdjusting.
  ///
  /// In en, this message translates to:
  /// **'Adjusting'**
  String get entryTypeAdjusting;

  /// No description provided for @entryTypeClosing.
  ///
  /// In en, this message translates to:
  /// **'Closing'**
  String get entryTypeClosing;

  /// No description provided for @entryTypeReversing.
  ///
  /// In en, this message translates to:
  /// **'Reversing'**
  String get entryTypeReversing;

  /// No description provided for @reversedByLabel.
  ///
  /// In en, this message translates to:
  /// **'Reversed by {no}'**
  String reversedByLabel(String no);

  /// No description provided for @reversesLabel.
  ///
  /// In en, this message translates to:
  /// **'Reverses {no}'**
  String reversesLabel(String no);

  /// No description provided for @newEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'New journal entry'**
  String get newEntryTitle;

  /// No description provided for @editEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit draft'**
  String get editEntryTitle;

  /// No description provided for @actionNewEntry.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get actionNewEntry;

  /// No description provided for @actionSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get actionSaveDraft;

  /// No description provided for @actionPost.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get actionPost;

  /// No description provided for @actionReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get actionReverse;

  /// No description provided for @actionAddLine.
  ///
  /// In en, this message translates to:
  /// **'Add line'**
  String get actionAddLine;

  /// No description provided for @actionLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get actionLoadMore;

  /// No description provided for @entryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get entryDateLabel;

  /// No description provided for @entryTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Entry type'**
  String get entryTypeLabel;

  /// No description provided for @referenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get referenceLabel;

  /// No description provided for @explanationLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get explanationLabel;

  /// No description provided for @explanationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Owner invested cash into the business'**
  String get explanationHint;

  /// No description provided for @journalLinesLabel.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get journalLinesLabel;

  /// No description provided for @accountLabel.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountLabel;

  /// No description provided for @selectAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Select account'**
  String get selectAccountHint;

  /// No description provided for @totalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalLabel;

  /// No description provided for @differenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Out of balance by {amount}'**
  String differenceLabel(String amount);

  /// No description provided for @balancedLabel.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get balancedLabel;

  /// No description provided for @postBlockerDescription.
  ///
  /// In en, this message translates to:
  /// **'Add a description to post.'**
  String get postBlockerDescription;

  /// No description provided for @postBlockerIncompleteLine.
  ///
  /// In en, this message translates to:
  /// **'Each line needs an account and either a debit or a credit.'**
  String get postBlockerIncompleteLine;

  /// No description provided for @postBlockerTooFewLines.
  ///
  /// In en, this message translates to:
  /// **'Add at least two lines to post.'**
  String get postBlockerTooFewLines;

  /// No description provided for @postBlockerUnbalanced.
  ///
  /// In en, this message translates to:
  /// **'Total debits must equal total credits to post.'**
  String get postBlockerUnbalanced;

  /// No description provided for @validationAmount.
  ///
  /// In en, this message translates to:
  /// **'Invalid amount'**
  String get validationAmount;

  /// No description provided for @postEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Post this entry?'**
  String get postEntryTitle;

  /// No description provided for @postEntryMessage.
  ///
  /// In en, this message translates to:
  /// **'Posted entries can\'t be edited or deleted. To correct one later, reverse it.'**
  String get postEntryMessage;

  /// No description provided for @deleteDraftTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete draft?'**
  String get deleteDraftTitle;

  /// No description provided for @deleteDraftMessage.
  ///
  /// In en, this message translates to:
  /// **'This draft will be removed.'**
  String get deleteDraftMessage;

  /// No description provided for @reverseEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse {no}?'**
  String reverseEntryTitle(String no);

  /// No description provided for @reverseEntryMessage.
  ///
  /// In en, this message translates to:
  /// **'A new entry with debits and credits swapped will be posted on {date}.'**
  String reverseEntryMessage(DateTime date);

  /// No description provided for @actionChangeDate.
  ///
  /// In en, this message translates to:
  /// **'Change date'**
  String get actionChangeDate;

  /// No description provided for @reversalDateHelp.
  ///
  /// In en, this message translates to:
  /// **'Reversal date'**
  String get reversalDateHelp;

  /// No description provided for @entrySaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get entrySaved;

  /// No description provided for @entryPosted.
  ///
  /// In en, this message translates to:
  /// **'Posted as {no}'**
  String entryPosted(String no);

  /// No description provided for @entryReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversal posted as {no}'**
  String entryReversed(String no);

  /// No description provided for @entryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Draft deleted'**
  String get entryDeleted;

  /// No description provided for @noEntries.
  ///
  /// In en, this message translates to:
  /// **'No journal entries yet.'**
  String get noEntries;

  /// No description provided for @noEntriesHint.
  ///
  /// In en, this message translates to:
  /// **'Record your first transaction with New entry.'**
  String get noEntriesHint;

  /// No description provided for @errorEntryNotBalanced.
  ///
  /// In en, this message translates to:
  /// **'Total debits must equal total credits.'**
  String get errorEntryNotBalanced;

  /// No description provided for @errorEntryNeedsTwoLines.
  ///
  /// In en, this message translates to:
  /// **'An entry needs at least two lines.'**
  String get errorEntryNeedsTwoLines;

  /// No description provided for @errorEntryAlreadyPosted.
  ///
  /// In en, this message translates to:
  /// **'This entry is already posted and can\'t be changed.'**
  String get errorEntryAlreadyPosted;

  /// No description provided for @errorEntryInactiveAccount.
  ///
  /// In en, this message translates to:
  /// **'One of the accounts is inactive. Activate it or choose another account.'**
  String get errorEntryInactiveAccount;

  /// No description provided for @errorFiscalYearClosed.
  ///
  /// In en, this message translates to:
  /// **'That date falls in a closed financial year.'**
  String get errorFiscalYearClosed;

  /// No description provided for @errorEntryAlreadyReversed.
  ///
  /// In en, this message translates to:
  /// **'This entry has already been reversed.'**
  String get errorEntryAlreadyReversed;

  /// No description provided for @errorEntryNotReversible.
  ///
  /// In en, this message translates to:
  /// **'Only posted general or adjusting entries can be reversed.'**
  String get errorEntryNotReversible;

  /// No description provided for @errorReversalBeforeOriginal.
  ///
  /// In en, this message translates to:
  /// **'The reversal can\'t be dated before the original entry.'**
  String get errorReversalBeforeOriginal;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsTitle;

  /// No description provided for @ledgerTitle.
  ///
  /// In en, this message translates to:
  /// **'General Ledger'**
  String get ledgerTitle;

  /// No description provided for @ledgerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Each account\'s posted entries with a running balance'**
  String get ledgerSubtitle;

  /// No description provided for @trialBalanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Trial Balance'**
  String get trialBalanceTitle;

  /// No description provided for @trialBalanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every account\'s balance as at a date; debits must equal credits'**
  String get trialBalanceSubtitle;

  /// No description provided for @fromDateLabel.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromDateLabel;

  /// No description provided for @toDateLabel.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toDateLabel;

  /// No description provided for @asOfDateLabel.
  ///
  /// In en, this message translates to:
  /// **'As at'**
  String get asOfDateLabel;

  /// No description provided for @asAtDate.
  ///
  /// In en, this message translates to:
  /// **'As at {date}'**
  String asAtDate(DateTime date);

  /// No description provided for @entryNoLabel.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get entryNoLabel;

  /// No description provided for @balanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balanceLabel;

  /// No description provided for @drShort.
  ///
  /// In en, this message translates to:
  /// **'Dr'**
  String get drShort;

  /// No description provided for @crShort.
  ///
  /// In en, this message translates to:
  /// **'Cr'**
  String get crShort;

  /// No description provided for @balanceBroughtForward.
  ///
  /// In en, this message translates to:
  /// **'Balance b/f'**
  String get balanceBroughtForward;

  /// No description provided for @balanceCarriedDown.
  ///
  /// In en, this message translates to:
  /// **'Balance c/d'**
  String get balanceCarriedDown;

  /// No description provided for @ledgerChooseAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose an account to see its ledger.'**
  String get ledgerChooseAccount;

  /// No description provided for @ledgerNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No posted entries in this period.'**
  String get ledgerNoActivity;

  /// No description provided for @adjustedLabel.
  ///
  /// In en, this message translates to:
  /// **'Adjusted'**
  String get adjustedLabel;

  /// No description provided for @unadjustedLabel.
  ///
  /// In en, this message translates to:
  /// **'Unadjusted'**
  String get unadjustedLabel;

  /// No description provided for @hideZeroBalancesLabel.
  ///
  /// In en, this message translates to:
  /// **'Hide zero balances'**
  String get hideZeroBalancesLabel;

  /// No description provided for @trialBalanceEmpty.
  ///
  /// In en, this message translates to:
  /// **'No posted entries up to this date.'**
  String get trialBalanceEmpty;

  /// No description provided for @trialBalanceAgrees.
  ///
  /// In en, this message translates to:
  /// **'Totals agree'**
  String get trialBalanceAgrees;

  /// No description provided for @trialBalanceDisagrees.
  ///
  /// In en, this message translates to:
  /// **'Totals differ by {amount}'**
  String trialBalanceDisagrees(String amount);

  /// No description provided for @abnormalBalanceHint.
  ///
  /// In en, this message translates to:
  /// **'Balance is on the opposite side to this account\'s normal balance'**
  String get abnormalBalanceHint;

  /// No description provided for @netProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get netProfit;

  /// No description provided for @netLoss.
  ///
  /// In en, this message translates to:
  /// **'Net loss'**
  String get netLoss;

  /// No description provided for @profitAndLossLabel.
  ///
  /// In en, this message translates to:
  /// **'Profit and loss'**
  String get profitAndLossLabel;

  /// No description provided for @financialPositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Financial position'**
  String get financialPositionLabel;

  /// No description provided for @accountingEquation.
  ///
  /// In en, this message translates to:
  /// **'Assets = Liabilities + Equity + Net profit'**
  String get accountingEquation;

  /// No description provided for @recentEntriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent journal entries'**
  String get recentEntriesTitle;

  /// No description provided for @noPostedEntries.
  ///
  /// In en, this message translates to:
  /// **'No posted entries yet.'**
  String get noPostedEntries;

  /// No description provided for @skipLoginSigningIn.
  ///
  /// In en, this message translates to:
  /// **'Opening the app…'**
  String get skipLoginSigningIn;

  /// No description provided for @skipLoginNotice.
  ///
  /// In en, this message translates to:
  /// **'Development mode: login is skipped and you are using an anonymous account.'**
  String get skipLoginNotice;

  /// No description provided for @anonymousUser.
  ///
  /// In en, this message translates to:
  /// **'Anonymous user'**
  String get anonymousUser;

  /// No description provided for @errorAnonymousDisabled.
  ///
  /// In en, this message translates to:
  /// **'Anonymous sign-ins are turned off in Supabase. Turn on \"Allow anonymous sign-ins\" under Authentication → Sign In / Providers, or set SKIP_LOGIN to false.'**
  String get errorAnonymousDisabled;

  /// No description provided for @postClosingLabel.
  ///
  /// In en, this message translates to:
  /// **'Post-closing'**
  String get postClosingLabel;

  /// No description provided for @worksheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Worksheet'**
  String get worksheetTitle;

  /// No description provided for @worksheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'10-column worksheet from trial balance to balance sheet'**
  String get worksheetSubtitle;

  /// No description provided for @statementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Financial Statements'**
  String get statementsTitle;

  /// No description provided for @statementsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Profit or loss, changes in equity, financial position and cash flows'**
  String get statementsSubtitle;

  /// No description provided for @closingTitle.
  ///
  /// In en, this message translates to:
  /// **'Year-End Closing'**
  String get closingTitle;

  /// No description provided for @closingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Close revenue, expenses and drawings to capital, then lock the year'**
  String get closingSubtitle;

  /// No description provided for @fiscalYearLabel.
  ///
  /// In en, this message translates to:
  /// **'Financial year'**
  String get fiscalYearLabel;

  /// No description provided for @fiscalYearRange.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String fiscalYearRange(DateTime start, DateTime end);

  /// No description provided for @closedTag.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closedTag;

  /// No description provided for @yearClosedOn.
  ///
  /// In en, this message translates to:
  /// **'Closed on {date}'**
  String yearClosedOn(DateTime date);

  /// No description provided for @wsTrialBalance.
  ///
  /// In en, this message translates to:
  /// **'Trial balance'**
  String get wsTrialBalance;

  /// No description provided for @wsAdjustments.
  ///
  /// In en, this message translates to:
  /// **'Adjustments'**
  String get wsAdjustments;

  /// No description provided for @wsAdjustedTrialBalance.
  ///
  /// In en, this message translates to:
  /// **'Adjusted trial balance'**
  String get wsAdjustedTrialBalance;

  /// No description provided for @wsIncomeStatement.
  ///
  /// In en, this message translates to:
  /// **'Income statement'**
  String get wsIncomeStatement;

  /// No description provided for @wsBalanceSheet.
  ///
  /// In en, this message translates to:
  /// **'Balance sheet'**
  String get wsBalanceSheet;

  /// No description provided for @worksheetBalances.
  ///
  /// In en, this message translates to:
  /// **'All columns agree'**
  String get worksheetBalances;

  /// No description provided for @worksheetUnbalanced.
  ///
  /// In en, this message translates to:
  /// **'Columns do not agree'**
  String get worksheetUnbalanced;

  /// No description provided for @worksheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'No posted entries in this financial year yet.'**
  String get worksheetEmpty;

  /// No description provided for @incomeStatementTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of Profit or Loss'**
  String get incomeStatementTitle;

  /// No description provided for @changesInEquityTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of Changes in Equity'**
  String get changesInEquityTitle;

  /// No description provided for @financialPositionTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of Financial Position'**
  String get financialPositionTitle;

  /// No description provided for @forPeriodEnded.
  ///
  /// In en, this message translates to:
  /// **'For the period ended {date}'**
  String forPeriodEnded(DateTime date);

  /// No description provided for @totalRevenue.
  ///
  /// In en, this message translates to:
  /// **'Total revenue'**
  String get totalRevenue;

  /// No description provided for @totalExpenses.
  ///
  /// In en, this message translates to:
  /// **'Total expenses'**
  String get totalExpenses;

  /// No description provided for @openingCapital.
  ///
  /// In en, this message translates to:
  /// **'Capital at start of period'**
  String get openingCapital;

  /// No description provided for @capitalIntroduced.
  ///
  /// In en, this message translates to:
  /// **'Add: Capital introduced'**
  String get capitalIntroduced;

  /// No description provided for @addNetProfit.
  ///
  /// In en, this message translates to:
  /// **'Add: Net profit'**
  String get addNetProfit;

  /// No description provided for @lessNetLoss.
  ///
  /// In en, this message translates to:
  /// **'Less: Net loss'**
  String get lessNetLoss;

  /// No description provided for @lessDrawings.
  ///
  /// In en, this message translates to:
  /// **'Less: Drawings'**
  String get lessDrawings;

  /// No description provided for @closingCapital.
  ///
  /// In en, this message translates to:
  /// **'Capital at end of period'**
  String get closingCapital;

  /// No description provided for @totalAssets.
  ///
  /// In en, this message translates to:
  /// **'Total assets'**
  String get totalAssets;

  /// No description provided for @totalLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Total liabilities'**
  String get totalLiabilities;

  /// No description provided for @ownersEquity.
  ///
  /// In en, this message translates to:
  /// **'Owner\'s equity'**
  String get ownersEquity;

  /// No description provided for @totalLiabilitiesEquity.
  ///
  /// In en, this message translates to:
  /// **'Total liabilities and equity'**
  String get totalLiabilitiesEquity;

  /// No description provided for @statementBalances.
  ///
  /// In en, this message translates to:
  /// **'Assets = Liabilities + Equity'**
  String get statementBalances;

  /// No description provided for @statementUnbalanced.
  ///
  /// In en, this message translates to:
  /// **'Assets and liabilities + equity differ by {amount}'**
  String statementUnbalanced(String amount);

  /// No description provided for @closingNoOpenYear.
  ///
  /// In en, this message translates to:
  /// **'No open financial year with posted entries.'**
  String get closingNoOpenYear;

  /// No description provided for @closingCapitalAccount.
  ///
  /// In en, this message translates to:
  /// **'Capital account'**
  String get closingCapitalAccount;

  /// No description provided for @closingIncomeSummaryAccount.
  ///
  /// In en, this message translates to:
  /// **'Income Summary account'**
  String get closingIncomeSummaryAccount;

  /// No description provided for @closingStepsTitle.
  ///
  /// In en, this message translates to:
  /// **'Closing entries to post on {date}'**
  String closingStepsTitle(DateTime date);

  /// No description provided for @closingStep1.
  ///
  /// In en, this message translates to:
  /// **'Close revenue accounts to Income Summary'**
  String get closingStep1;

  /// No description provided for @closingStep2.
  ///
  /// In en, this message translates to:
  /// **'Close expense accounts to Income Summary'**
  String get closingStep2;

  /// No description provided for @closingStep3.
  ///
  /// In en, this message translates to:
  /// **'Close Income Summary to Capital'**
  String get closingStep3;

  /// No description provided for @closingStep4.
  ///
  /// In en, this message translates to:
  /// **'Close Drawings to Capital'**
  String get closingStep4;

  /// No description provided for @capitalAfterClosing.
  ///
  /// In en, this message translates to:
  /// **'Capital after closing'**
  String get capitalAfterClosing;

  /// No description provided for @actionCloseYear.
  ///
  /// In en, this message translates to:
  /// **'Close financial year'**
  String get actionCloseYear;

  /// No description provided for @closeYearConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Close this financial year?'**
  String get closeYearConfirmTitle;

  /// No description provided for @closeYearConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This posts the closing entries and locks {start} – {end}. Nothing can be posted into this year afterwards, and it can\'t be undone.'**
  String closeYearConfirmMessage(DateTime start, DateTime end);

  /// No description provided for @yearClosed.
  ///
  /// In en, this message translates to:
  /// **'Financial year closed'**
  String get yearClosed;

  /// No description provided for @actionViewPostClosingTb.
  ///
  /// In en, this message translates to:
  /// **'View post-closing trial balance'**
  String get actionViewPostClosingTb;

  /// No description provided for @errorEarlierYearOpen.
  ///
  /// In en, this message translates to:
  /// **'Close the earlier financial year first.'**
  String get errorEarlierYearOpen;

  /// No description provided for @errorDraftsInYear.
  ///
  /// In en, this message translates to:
  /// **'Post or delete the draft entries dated in this year first.'**
  String get errorDraftsInYear;

  /// No description provided for @errorInvalidClosingAccounts.
  ///
  /// In en, this message translates to:
  /// **'Choose two different equity accounts with a credit normal balance for Capital and Income Summary.'**
  String get errorInvalidClosingAccounts;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'optional'**
  String get optional;

  /// No description provided for @actionExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get actionExportPdf;

  /// No description provided for @lessItem.
  ///
  /// In en, this message translates to:
  /// **'Less: {name}'**
  String lessItem(String name);

  /// No description provided for @netRevenue.
  ///
  /// In en, this message translates to:
  /// **'Net revenue'**
  String get netRevenue;

  /// No description provided for @lessCostOfSales.
  ///
  /// In en, this message translates to:
  /// **'Less: Cost of sales'**
  String get lessCostOfSales;

  /// No description provided for @grossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get grossProfit;

  /// No description provided for @grossLoss.
  ///
  /// In en, this message translates to:
  /// **'Gross loss'**
  String get grossLoss;

  /// No description provided for @addOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Add: Other income'**
  String get addOtherIncome;

  /// No description provided for @totalOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Total other income'**
  String get totalOtherIncome;

  /// No description provided for @lessExpenses.
  ///
  /// In en, this message translates to:
  /// **'Less: Expenses'**
  String get lessExpenses;

  /// No description provided for @profitForPeriod.
  ///
  /// In en, this message translates to:
  /// **'Profit for the period'**
  String get profitForPeriod;

  /// No description provided for @lossForPeriod.
  ///
  /// In en, this message translates to:
  /// **'Loss for the period'**
  String get lossForPeriod;

  /// No description provided for @assetsHeading.
  ///
  /// In en, this message translates to:
  /// **'ASSETS'**
  String get assetsHeading;

  /// No description provided for @nonCurrentAssets.
  ///
  /// In en, this message translates to:
  /// **'Non-current assets'**
  String get nonCurrentAssets;

  /// No description provided for @totalNonCurrentAssets.
  ///
  /// In en, this message translates to:
  /// **'Total non-current assets'**
  String get totalNonCurrentAssets;

  /// No description provided for @currentAssets.
  ///
  /// In en, this message translates to:
  /// **'Current assets'**
  String get currentAssets;

  /// No description provided for @totalCurrentAssets.
  ///
  /// In en, this message translates to:
  /// **'Total current assets'**
  String get totalCurrentAssets;

  /// No description provided for @equityAndLiabilitiesHeading.
  ///
  /// In en, this message translates to:
  /// **'EQUITY AND LIABILITIES'**
  String get equityAndLiabilitiesHeading;

  /// No description provided for @equityHeading.
  ///
  /// In en, this message translates to:
  /// **'Equity'**
  String get equityHeading;

  /// No description provided for @capitalLine.
  ///
  /// In en, this message translates to:
  /// **'Capital'**
  String get capitalLine;

  /// No description provided for @closingEquity.
  ///
  /// In en, this message translates to:
  /// **'Closing equity'**
  String get closingEquity;

  /// No description provided for @nonCurrentLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Non-current liabilities'**
  String get nonCurrentLiabilities;

  /// No description provided for @totalNonCurrentLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Total non-current liabilities'**
  String get totalNonCurrentLiabilities;

  /// No description provided for @currentLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Current liabilities'**
  String get currentLiabilities;

  /// No description provided for @totalCurrentLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Total current liabilities'**
  String get totalCurrentLiabilities;

  /// No description provided for @cashFlowTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of Cash Flows'**
  String get cashFlowTitle;

  /// No description provided for @cfOperating.
  ///
  /// In en, this message translates to:
  /// **'Cash flows from operating activities'**
  String get cfOperating;

  /// No description provided for @cfCustomers.
  ///
  /// In en, this message translates to:
  /// **'Cash received from customers'**
  String get cfCustomers;

  /// No description provided for @cfSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Cash paid to suppliers and employees'**
  String get cfSuppliers;

  /// No description provided for @cfOtherOperating.
  ///
  /// In en, this message translates to:
  /// **'Other operating cash flows'**
  String get cfOtherOperating;

  /// No description provided for @cfNetOperating.
  ///
  /// In en, this message translates to:
  /// **'Net cash from / (used in) operating activities'**
  String get cfNetOperating;

  /// No description provided for @cfInvesting.
  ///
  /// In en, this message translates to:
  /// **'Cash flows from investing activities'**
  String get cfInvesting;

  /// No description provided for @cfNetInvesting.
  ///
  /// In en, this message translates to:
  /// **'Net cash from / (used in) investing activities'**
  String get cfNetInvesting;

  /// No description provided for @cfFinancing.
  ///
  /// In en, this message translates to:
  /// **'Cash flows from financing activities'**
  String get cfFinancing;

  /// No description provided for @cfNetFinancing.
  ///
  /// In en, this message translates to:
  /// **'Net cash from / (used in) financing activities'**
  String get cfNetFinancing;

  /// No description provided for @cfNetChange.
  ///
  /// In en, this message translates to:
  /// **'Net increase / (decrease) in cash'**
  String get cfNetChange;

  /// No description provided for @cfOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening cash and cash equivalents'**
  String get cfOpening;

  /// No description provided for @cfClosing.
  ///
  /// In en, this message translates to:
  /// **'Closing cash and cash equivalents'**
  String get cfClosing;

  /// No description provided for @cfReconciles.
  ///
  /// In en, this message translates to:
  /// **'Agrees with the cash balance in the ledger'**
  String get cfReconciles;

  /// No description provided for @cfNotReconciled.
  ///
  /// In en, this message translates to:
  /// **'Differs from the cash balance in the ledger by {amount}'**
  String cfNotReconciled(String amount);

  /// No description provided for @ledgerViewRunning.
  ///
  /// In en, this message translates to:
  /// **'Running balance'**
  String get ledgerViewRunning;

  /// No description provided for @ledgerViewTAccount.
  ///
  /// In en, this message translates to:
  /// **'T-account'**
  String get ledgerViewTAccount;

  /// No description provided for @sundries.
  ///
  /// In en, this message translates to:
  /// **'Sundries'**
  String get sundries;

  /// No description provided for @balanceBd.
  ///
  /// In en, this message translates to:
  /// **'Balance b/d'**
  String get balanceBd;

  /// No description provided for @balanceCd.
  ///
  /// In en, this message translates to:
  /// **'Balance c/d'**
  String get balanceCd;

  /// No description provided for @particularsLabel.
  ///
  /// In en, this message translates to:
  /// **'Particulars'**
  String get particularsLabel;

  /// No description provided for @folioLabel.
  ///
  /// In en, this message translates to:
  /// **'Folio'**
  String get folioLabel;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @accountGroupLabel.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get accountGroupLabel;

  /// No description provided for @actionPickFromList.
  ///
  /// In en, this message translates to:
  /// **'Pick from the account list'**
  String get actionPickFromList;

  /// No description provided for @templatePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Account list'**
  String get templatePickerTitle;

  /// No description provided for @templateSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search, e.g. rent, gas, equipment'**
  String get templateSearchHint;

  /// No description provided for @templateNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No account matches. Close this list and type your own.'**
  String get templateNoMatch;

  /// No description provided for @isCashLabel.
  ///
  /// In en, this message translates to:
  /// **'Counts as cash'**
  String get isCashLabel;

  /// No description provided for @isCashHint.
  ///
  /// In en, this message translates to:
  /// **'Shown in the statement of cash flows'**
  String get isCashHint;

  /// No description provided for @systemTag.
  ///
  /// In en, this message translates to:
  /// **'Used by app'**
  String get systemTag;

  /// No description provided for @cashTag.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cashTag;

  /// No description provided for @systemAccountNotice.
  ///
  /// In en, this message translates to:
  /// **'The app posts to this account automatically, so its group can\'t change and it can\'t be deleted or deactivated. You can still rename it.'**
  String get systemAccountNotice;

  /// No description provided for @errorSystemAccount.
  ///
  /// In en, this message translates to:
  /// **'The app uses this account, so it can\'t be deleted, deactivated or moved to another group.'**
  String get errorSystemAccount;

  /// No description provided for @accountSubtypeCurrentAsset.
  ///
  /// In en, this message translates to:
  /// **'Current assets'**
  String get accountSubtypeCurrentAsset;

  /// No description provided for @accountSectionCurrentAsset.
  ///
  /// In en, this message translates to:
  /// **'Cash, stock and money owed to you'**
  String get accountSectionCurrentAsset;

  /// No description provided for @accountSubtypeNonCurrentAsset.
  ///
  /// In en, this message translates to:
  /// **'Non-current assets'**
  String get accountSubtypeNonCurrentAsset;

  /// No description provided for @accountSectionNonCurrentAsset.
  ///
  /// In en, this message translates to:
  /// **'Equipment, furniture and vehicles'**
  String get accountSectionNonCurrentAsset;

  /// No description provided for @accountSubtypeIntangibleAsset.
  ///
  /// In en, this message translates to:
  /// **'Intangible assets'**
  String get accountSubtypeIntangibleAsset;

  /// No description provided for @accountSectionIntangibleAsset.
  ///
  /// In en, this message translates to:
  /// **'Brand, software and licences'**
  String get accountSectionIntangibleAsset;

  /// No description provided for @accountSubtypeLongTermInvestment.
  ///
  /// In en, this message translates to:
  /// **'Financial assets'**
  String get accountSubtypeLongTermInvestment;

  /// No description provided for @accountSectionLongTermInvestment.
  ///
  /// In en, this message translates to:
  /// **'Long-term investments'**
  String get accountSectionLongTermInvestment;

  /// No description provided for @accountSubtypeCurrentLiability.
  ///
  /// In en, this message translates to:
  /// **'Current liabilities'**
  String get accountSubtypeCurrentLiability;

  /// No description provided for @accountSectionCurrentLiability.
  ///
  /// In en, this message translates to:
  /// **'Bills and debts due within a year'**
  String get accountSectionCurrentLiability;

  /// No description provided for @accountSubtypeNonCurrentLiability.
  ///
  /// In en, this message translates to:
  /// **'Non-current liabilities'**
  String get accountSubtypeNonCurrentLiability;

  /// No description provided for @accountSectionNonCurrentLiability.
  ///
  /// In en, this message translates to:
  /// **'Long-term loans'**
  String get accountSectionNonCurrentLiability;

  /// No description provided for @accountSubtypeCapital.
  ///
  /// In en, this message translates to:
  /// **'Capital'**
  String get accountSubtypeCapital;

  /// No description provided for @accountSectionCapital.
  ///
  /// In en, this message translates to:
  /// **'Owner\'s money in the business'**
  String get accountSectionCapital;

  /// No description provided for @accountSubtypeDrawings.
  ///
  /// In en, this message translates to:
  /// **'Drawings'**
  String get accountSubtypeDrawings;

  /// No description provided for @accountSectionDrawings.
  ///
  /// In en, this message translates to:
  /// **'Money the owner took out'**
  String get accountSectionDrawings;

  /// No description provided for @accountSubtypeIncomeSummary.
  ///
  /// In en, this message translates to:
  /// **'Income summary'**
  String get accountSubtypeIncomeSummary;

  /// No description provided for @accountSectionIncomeSummary.
  ///
  /// In en, this message translates to:
  /// **'Year-end closing'**
  String get accountSectionIncomeSummary;

  /// No description provided for @accountSubtypeShareCapital.
  ///
  /// In en, this message translates to:
  /// **'Share capital'**
  String get accountSubtypeShareCapital;

  /// No description provided for @accountSectionShareCapital.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get accountSectionShareCapital;

  /// No description provided for @accountSubtypeReserve.
  ///
  /// In en, this message translates to:
  /// **'Reserves'**
  String get accountSubtypeReserve;

  /// No description provided for @accountSectionReserve.
  ///
  /// In en, this message translates to:
  /// **'Reserves'**
  String get accountSectionReserve;

  /// No description provided for @accountSubtypeRetainedEarnings.
  ///
  /// In en, this message translates to:
  /// **'Retained earnings'**
  String get accountSubtypeRetainedEarnings;

  /// No description provided for @accountSectionRetainedEarnings.
  ///
  /// In en, this message translates to:
  /// **'Profits kept in the business'**
  String get accountSectionRetainedEarnings;

  /// No description provided for @accountSubtypeDividends.
  ///
  /// In en, this message translates to:
  /// **'Dividends'**
  String get accountSubtypeDividends;

  /// No description provided for @accountSectionDividends.
  ///
  /// In en, this message translates to:
  /// **'Dividends paid to owners'**
  String get accountSectionDividends;

  /// No description provided for @accountSubtypeSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get accountSubtypeSales;

  /// No description provided for @accountSectionSales.
  ///
  /// In en, this message translates to:
  /// **'Money from selling food and drinks'**
  String get accountSectionSales;

  /// No description provided for @accountSubtypeSalesContra.
  ///
  /// In en, this message translates to:
  /// **'Sales returns and discounts'**
  String get accountSubtypeSalesContra;

  /// No description provided for @accountSectionSalesContra.
  ///
  /// In en, this message translates to:
  /// **'Refunds and discounts given'**
  String get accountSectionSalesContra;

  /// No description provided for @accountSubtypeOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Other income'**
  String get accountSubtypeOtherIncome;

  /// No description provided for @accountSectionOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Other money coming in'**
  String get accountSectionOtherIncome;

  /// No description provided for @accountSubtypeCostOfSales.
  ///
  /// In en, this message translates to:
  /// **'Cost of sales'**
  String get accountSubtypeCostOfSales;

  /// No description provided for @accountSectionCostOfSales.
  ///
  /// In en, this message translates to:
  /// **'Cost of the food sold'**
  String get accountSectionCostOfSales;

  /// No description provided for @accountSubtypeOperatingExpense.
  ///
  /// In en, this message translates to:
  /// **'Operating expenses'**
  String get accountSubtypeOperatingExpense;

  /// No description provided for @accountSectionOperatingExpense.
  ///
  /// In en, this message translates to:
  /// **'Running costs'**
  String get accountSectionOperatingExpense;

  /// No description provided for @accountSubtypeFinanceCost.
  ///
  /// In en, this message translates to:
  /// **'Finance costs'**
  String get accountSubtypeFinanceCost;

  /// No description provided for @accountSectionFinanceCost.
  ///
  /// In en, this message translates to:
  /// **'Loan interest'**
  String get accountSectionFinanceCost;

  /// No description provided for @accountSubtypeTaxExpense.
  ///
  /// In en, this message translates to:
  /// **'Tax expense'**
  String get accountSubtypeTaxExpense;

  /// No description provided for @accountSectionTaxExpense.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get accountSectionTaxExpense;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get navBooks;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @booksTitle.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get booksTitle;

  /// No description provided for @journalHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every entry, written by you or by the app'**
  String get journalHubSubtitle;

  /// No description provided for @chartHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The list of accounts the shop uses'**
  String get chartHubSubtitle;

  /// No description provided for @moreTitle.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, your account and sign out'**
  String get profileSubtitle;

  /// No description provided for @reportsShopSection.
  ///
  /// In en, this message translates to:
  /// **'Shop reports'**
  String get reportsShopSection;

  /// No description provided for @reportsAccountantSection.
  ///
  /// In en, this message translates to:
  /// **'For your accountant'**
  String get reportsAccountantSection;

  /// No description provided for @reportPlSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Is the shop making money?'**
  String get reportPlSubtitle;

  /// No description provided for @reportFpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What the shop owns and owes'**
  String get reportFpSubtitle;

  /// No description provided for @reportCfSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where the cash came from and where it went'**
  String get reportCfSubtitle;

  /// No description provided for @reportEquitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'How your capital changed'**
  String get reportEquitySubtitle;

  /// No description provided for @homeCashTitle.
  ///
  /// In en, this message translates to:
  /// **'Money you have now'**
  String get homeCashTitle;

  /// No description provided for @homeSalesToday.
  ///
  /// In en, this message translates to:
  /// **'Sales today'**
  String get homeSalesToday;

  /// No description provided for @homeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday: {amount}'**
  String homeYesterday(String amount);

  /// No description provided for @homeThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get homeThisMonth;

  /// No description provided for @homeMonthSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get homeMonthSales;

  /// No description provided for @homeMonthCosts.
  ///
  /// In en, this message translates to:
  /// **'Costs'**
  String get homeMonthCosts;

  /// No description provided for @homeMonthProfit.
  ///
  /// In en, this message translates to:
  /// **'Profit (estimate)'**
  String get homeMonthProfit;

  /// No description provided for @homeMonthLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss (estimate)'**
  String get homeMonthLoss;

  /// No description provided for @homeProfitNote.
  ///
  /// In en, this message translates to:
  /// **'Sales less the cost of food sold and running costs. The Profit or Loss report has the final figures.'**
  String get homeProfitNote;

  /// No description provided for @homeQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get homeQuickActions;

  /// No description provided for @actionOwnerIn.
  ///
  /// In en, this message translates to:
  /// **'Owner put money in'**
  String get actionOwnerIn;

  /// No description provided for @actionOwnerOut.
  ///
  /// In en, this message translates to:
  /// **'Owner took money out'**
  String get actionOwnerOut;

  /// No description provided for @entrySourceManual.
  ///
  /// In en, this message translates to:
  /// **'Journal entry'**
  String get entrySourceManual;

  /// No description provided for @entrySourceOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening balances'**
  String get entrySourceOpening;

  /// No description provided for @entrySourceOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner money'**
  String get entrySourceOwner;

  /// No description provided for @entrySourceSale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get entrySourceSale;

  /// No description provided for @entrySourceSaleCogs.
  ///
  /// In en, this message translates to:
  /// **'Cost of food sold'**
  String get entrySourceSaleCogs;

  /// No description provided for @entrySourceExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get entrySourceExpense;

  /// No description provided for @entrySourceStockPurchase.
  ///
  /// In en, this message translates to:
  /// **'Stock bought'**
  String get entrySourceStockPurchase;

  /// No description provided for @entrySourceStockAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Stock adjustment'**
  String get entrySourceStockAdjustment;

  /// No description provided for @accountingEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Accounting entry'**
  String get accountingEntryTitle;

  /// No description provided for @accountingEntryHint.
  ///
  /// In en, this message translates to:
  /// **'What this records in the books'**
  String get accountingEntryHint;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your shop'**
  String get onboardingTitle;

  /// No description provided for @onboardingStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String onboardingStepOf(int step, int total);

  /// No description provided for @onboardingPaymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'How do customers pay?'**
  String get onboardingPaymentsTitle;

  /// No description provided for @onboardingPaymentsHint.
  ///
  /// In en, this message translates to:
  /// **'Cash is always on. You can change the rest later in More → Payment methods.'**
  String get onboardingPaymentsHint;

  /// No description provided for @paymentKindCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get paymentKindCash;

  /// No description provided for @paymentKindDuitnow.
  ///
  /// In en, this message translates to:
  /// **'DuitNow QR'**
  String get paymentKindDuitnow;

  /// No description provided for @paymentKindCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get paymentKindCard;

  /// No description provided for @paymentKindBank.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get paymentKindBank;

  /// No description provided for @paymentKindEwallet.
  ///
  /// In en, this message translates to:
  /// **'E-wallet'**
  String get paymentKindEwallet;

  /// No description provided for @onboardingMoneyTitle.
  ///
  /// In en, this message translates to:
  /// **'How much money does the shop have today?'**
  String get onboardingMoneyTitle;

  /// No description provided for @onboardingMoneyHint.
  ///
  /// In en, this message translates to:
  /// **'Count the cash drawer and check the shop\'s bank balance. Leave empty if none.'**
  String get onboardingMoneyHint;

  /// No description provided for @openingCashDrawer.
  ///
  /// In en, this message translates to:
  /// **'Cash in the drawer'**
  String get openingCashDrawer;

  /// No description provided for @openingBank.
  ///
  /// In en, this message translates to:
  /// **'Money in the bank'**
  String get openingBank;

  /// No description provided for @onboardingOwnedTitle.
  ///
  /// In en, this message translates to:
  /// **'What does the shop already own?'**
  String get onboardingOwnedTitle;

  /// No description provided for @onboardingOwnedHint.
  ///
  /// In en, this message translates to:
  /// **'Roughly what each is worth today. Skip anything the shop doesn\'t have.'**
  String get onboardingOwnedHint;

  /// No description provided for @openingStock.
  ///
  /// In en, this message translates to:
  /// **'Ingredients and packaging in stock'**
  String get openingStock;

  /// No description provided for @openingKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen equipment (griddle, fryer, fridge)'**
  String get openingKitchen;

  /// No description provided for @openingFurniture.
  ///
  /// In en, this message translates to:
  /// **'Tables, chairs and signboard'**
  String get openingFurniture;

  /// No description provided for @openingVehicles.
  ///
  /// In en, this message translates to:
  /// **'Motorcycle or van'**
  String get openingVehicles;

  /// No description provided for @openingPos.
  ///
  /// In en, this message translates to:
  /// **'POS, tablet or printer'**
  String get openingPos;

  /// No description provided for @openingRenovation.
  ///
  /// In en, this message translates to:
  /// **'Shop renovation'**
  String get openingRenovation;

  /// No description provided for @onboardingOwedTitle.
  ///
  /// In en, this message translates to:
  /// **'Does the shop owe anyone money?'**
  String get onboardingOwedTitle;

  /// No description provided for @onboardingOwedHint.
  ///
  /// In en, this message translates to:
  /// **'Unpaid supplier bills and loans. Leave empty if none.'**
  String get onboardingOwedHint;

  /// No description provided for @openingSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Unpaid supplier bills'**
  String get openingSuppliers;

  /// No description provided for @openingShortLoan.
  ///
  /// In en, this message translates to:
  /// **'Loans to repay within a year'**
  String get openingShortLoan;

  /// No description provided for @openingBankLoan.
  ///
  /// In en, this message translates to:
  /// **'Long-term bank loan'**
  String get openingBankLoan;

  /// No description provided for @onboardingSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your starting position'**
  String get onboardingSummaryTitle;

  /// No description provided for @onboardingHas.
  ///
  /// In en, this message translates to:
  /// **'The shop has'**
  String get onboardingHas;

  /// No description provided for @onboardingOwes.
  ///
  /// In en, this message translates to:
  /// **'The shop owes'**
  String get onboardingOwes;

  /// No description provided for @onboardingCapital.
  ///
  /// In en, this message translates to:
  /// **'Your capital (what you\'ve put in)'**
  String get onboardingCapital;

  /// No description provided for @onboardingCapitalNegative.
  ///
  /// In en, this message translates to:
  /// **'The shop owes more than it has, so your capital starts below zero.'**
  String get onboardingCapitalNegative;

  /// No description provided for @onboardingDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Starting date'**
  String get onboardingDateLabel;

  /// No description provided for @actionNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get actionNext;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @actionFinishSetup.
  ///
  /// In en, this message translates to:
  /// **'Start using BurgerBoss'**
  String get actionFinishSetup;

  /// No description provided for @errorAlreadyOnboarded.
  ///
  /// In en, this message translates to:
  /// **'This shop is already set up.'**
  String get errorAlreadyOnboarded;

  /// No description provided for @errorPaymentAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose a cash, bank or card settlement account.'**
  String get errorPaymentAccount;

  /// No description provided for @ownerMoneyInHint.
  ///
  /// In en, this message translates to:
  /// **'Your own money going into the shop, e.g. to buy equipment or top up the bank.'**
  String get ownerMoneyInHint;

  /// No description provided for @ownerMoneyOutHint.
  ///
  /// In en, this message translates to:
  /// **'Money you take from the shop for personal use. It isn\'t a shop expense.'**
  String get ownerMoneyOutHint;

  /// No description provided for @ownerMoneyIntoLabel.
  ///
  /// In en, this message translates to:
  /// **'Put into'**
  String get ownerMoneyIntoLabel;

  /// No description provided for @ownerMoneyFromLabel.
  ///
  /// In en, this message translates to:
  /// **'Taken from'**
  String get ownerMoneyFromLabel;

  /// No description provided for @noteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteLabel;

  /// No description provided for @ownerMoneyInSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. RM {amount} put into the shop.'**
  String ownerMoneyInSaved(String amount);

  /// No description provided for @ownerMoneyOutSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. RM {amount} taken out of the shop.'**
  String ownerMoneyOutSaved(String amount);

  /// No description provided for @paymentMethodsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get paymentMethodsTitle;

  /// No description provided for @paymentMethodsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How customers pay and where the money goes'**
  String get paymentMethodsSubtitle;

  /// No description provided for @paymentLandsIn.
  ///
  /// In en, this message translates to:
  /// **'Money goes to'**
  String get paymentLandsIn;

  /// No description provided for @navSpend.
  ///
  /// In en, this message translates to:
  /// **'Spend'**
  String get navSpend;

  /// No description provided for @spendTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get spendTitle;

  /// No description provided for @actionRecordExpense.
  ///
  /// In en, this message translates to:
  /// **'Record expense'**
  String get actionRecordExpense;

  /// No description provided for @expenseWhatFor.
  ///
  /// In en, this message translates to:
  /// **'What was it for?'**
  String get expenseWhatFor;

  /// No description provided for @expensePaidFrom.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get expensePaidFrom;

  /// No description provided for @expenseNotPaidYet.
  ///
  /// In en, this message translates to:
  /// **'Not paid yet'**
  String get expenseNotPaidYet;

  /// No description provided for @expenseNotPaidHint.
  ///
  /// In en, this message translates to:
  /// **'Saved as a bill to pay later. Find it under Bills not paid yet.'**
  String get expenseNotPaidHint;

  /// No description provided for @expensePayee.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get expensePayee;

  /// No description provided for @expensePayeeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. TNB, landlord, supplier'**
  String get expensePayeeHint;

  /// No description provided for @receiptLabel.
  ///
  /// In en, this message translates to:
  /// **'Receipt photo'**
  String get receiptLabel;

  /// No description provided for @actionTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get actionTakePhoto;

  /// No description provided for @actionChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get actionChoosePhoto;

  /// No description provided for @actionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get actionRemove;

  /// No description provided for @actionViewReceipt.
  ///
  /// In en, this message translates to:
  /// **'View receipt'**
  String get actionViewReceipt;

  /// No description provided for @expenseSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. RM {amount} spent.'**
  String expenseSaved(String amount);

  /// No description provided for @expenseBillSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. RM {amount} bill to pay later.'**
  String expenseBillSaved(String amount);

  /// No description provided for @spendInMonth.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}'**
  String spendInMonth(String month);

  /// No description provided for @spendByCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get spendByCategory;

  /// No description provided for @spendUnpaidTitle.
  ///
  /// In en, this message translates to:
  /// **'Bills not paid yet'**
  String get spendUnpaidTitle;

  /// No description provided for @spendUnpaidTotal.
  ///
  /// In en, this message translates to:
  /// **'{amount} to pay'**
  String spendUnpaidTotal(String amount);

  /// No description provided for @spendHistory.
  ///
  /// In en, this message translates to:
  /// **'Every expense this month'**
  String get spendHistory;

  /// No description provided for @spendEmpty.
  ///
  /// In en, this message translates to:
  /// **'No spending recorded this month.'**
  String get spendEmpty;

  /// No description provided for @expenseCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 expense} other{{count} expenses}}'**
  String expenseCount(int count);

  /// No description provided for @statusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get statusUnpaid;

  /// No description provided for @statusVoided.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusVoided;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @actionPayNow.
  ///
  /// In en, this message translates to:
  /// **'Pay now'**
  String get actionPayNow;

  /// No description provided for @payBillTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay this bill'**
  String get payBillTitle;

  /// No description provided for @actionCancelExpense.
  ///
  /// In en, this message translates to:
  /// **'Cancel expense'**
  String get actionCancelExpense;

  /// No description provided for @cancelExpenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this expense?'**
  String get cancelExpenseTitle;

  /// No description provided for @cancelExpenseMessage.
  ///
  /// In en, this message translates to:
  /// **'Use this for a mistake. The expense stays in the history marked cancelled, and the books are corrected.'**
  String get cancelExpenseMessage;

  /// No description provided for @reasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reasonLabel;

  /// No description provided for @actionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get actionConfirm;

  /// No description provided for @expensePaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String expensePaidOn(DateTime date);

  /// No description provided for @expenseCancelledBecause.
  ///
  /// In en, this message translates to:
  /// **'Cancelled: {reason}'**
  String expenseCancelledBecause(String reason);

  /// No description provided for @errorReceiptUpload.
  ///
  /// In en, this message translates to:
  /// **'The receipt photo couldn\'t be uploaded. Check your connection and try again.'**
  String get errorReceiptUpload;

  /// No description provided for @errorExpenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Choose what the expense was for.'**
  String get errorExpenseCategory;

  /// No description provided for @errorExpenseChanged.
  ///
  /// In en, this message translates to:
  /// **'This expense has already changed. Pull down to refresh.'**
  String get errorExpenseChanged;

  /// No description provided for @errorDateBeforeExpense.
  ///
  /// In en, this message translates to:
  /// **'The date can\'t be before the expense date.'**
  String get errorDateBeforeExpense;

  /// No description provided for @errorCategoryNameTaken.
  ///
  /// In en, this message translates to:
  /// **'A category with this name already exists.'**
  String get errorCategoryNameTaken;

  /// No description provided for @expenseCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense categories'**
  String get expenseCategoriesTitle;

  /// No description provided for @expenseCategoriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What you spend on, and the account each one is recorded in'**
  String get expenseCategoriesSubtitle;

  /// No description provided for @addCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get addCategoryTitle;

  /// No description provided for @editCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get editCategoryTitle;

  /// No description provided for @categoryNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get categoryNameLabel;

  /// No description provided for @categoryAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'Recorded in account'**
  String get categoryAccountLabel;

  /// No description provided for @actionAddCategory.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get actionAddCategory;

  /// No description provided for @spendingReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending by category'**
  String get spendingReportTitle;

  /// No description provided for @spendingReportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where the money went, month by month'**
  String get spendingReportSubtitle;

  /// No description provided for @expenseCategoryName.
  ///
  /// In en, this message translates to:
  /// **'{key, select, rent{Rent} electricity{Electricity} water{Water} gas{Cooking gas} internet{Internet and phone} wages{Staff wages} salaries{Staff salaries} packaging{Packaging} repairs{Repairs} cleaning{Cleaning} marketing{Advertising} delivery{Delivery} commission{Delivery app commission} card_fees{Card and QR fees} bank_charges{Bank charges} licences{Licences and permits} insurance{Insurance} other{Other}}'**
  String expenseCategoryName(String key);

  /// No description provided for @navSell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get navSell;

  /// No description provided for @posNewSale.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get posNewSale;

  /// No description provided for @posToday.
  ///
  /// In en, this message translates to:
  /// **'Today\'s sales'**
  String get posToday;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCategories;

  /// No description provided for @productCategoryName.
  ///
  /// In en, this message translates to:
  /// **'{key, select, burgers{Burgers} sides{Sides} drinks{Drinks} add_ons{Add-ons} other{Other}}'**
  String productCategoryName(String key);

  /// No description provided for @cartItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String cartItems(int count);

  /// No description provided for @actionCharge.
  ///
  /// In en, this message translates to:
  /// **'Charge {amount}'**
  String actionCharge(String amount);

  /// No description provided for @cartTitle.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get cartTitle;

  /// No description provided for @discountLabel.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discountLabel;

  /// No description provided for @subtotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotalLabel;

  /// No description provided for @actionClearCart.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get actionClearCart;

  /// No description provided for @checkoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get checkoutTitle;

  /// No description provided for @payWith.
  ///
  /// In en, this message translates to:
  /// **'Paid with'**
  String get payWith;

  /// No description provided for @actionSplitPayment.
  ///
  /// In en, this message translates to:
  /// **'Split payment'**
  String get actionSplitPayment;

  /// No description provided for @remainingLabel.
  ///
  /// In en, this message translates to:
  /// **'Still to pay: {amount}'**
  String remainingLabel(String amount);

  /// No description provided for @overpaidLabel.
  ///
  /// In en, this message translates to:
  /// **'Over by {amount}'**
  String overpaidLabel(String amount);

  /// No description provided for @cashGivenLabel.
  ///
  /// In en, this message translates to:
  /// **'Cash given by customer'**
  String get cashGivenLabel;

  /// No description provided for @changeLabel.
  ///
  /// In en, this message translates to:
  /// **'Change to give: {amount}'**
  String changeLabel(String amount);

  /// No description provided for @actionCompleteSale.
  ///
  /// In en, this message translates to:
  /// **'Complete sale'**
  String get actionCompleteSale;

  /// No description provided for @saleDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Sale #{no} done'**
  String saleDoneTitle(int no);

  /// No description provided for @saleNo.
  ///
  /// In en, this message translates to:
  /// **'Sale #{no}'**
  String saleNo(int no);

  /// No description provided for @saleStatusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get saleStatusRefunded;

  /// No description provided for @actionVoidSale.
  ///
  /// In en, this message translates to:
  /// **'Cancel sale'**
  String get actionVoidSale;

  /// No description provided for @voidSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this sale?'**
  String get voidSaleTitle;

  /// No description provided for @voidSaleMessage.
  ///
  /// In en, this message translates to:
  /// **'For a sale recorded by mistake. It stays in the list marked cancelled, and the books are corrected.'**
  String get voidSaleMessage;

  /// No description provided for @actionRefundSale.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get actionRefundSale;

  /// No description provided for @refundTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund this sale?'**
  String get refundTitle;

  /// No description provided for @refundMessage.
  ///
  /// In en, this message translates to:
  /// **'The customer gets {amount} back. It is recorded as a sales return.'**
  String refundMessage(String amount);

  /// No description provided for @refundFrom.
  ///
  /// In en, this message translates to:
  /// **'Money given back from'**
  String get refundFrom;

  /// No description provided for @posTodayEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sales yet today.'**
  String get posTodayEmpty;

  /// No description provided for @posTodayTotal.
  ///
  /// In en, this message translates to:
  /// **'Today so far: {amount}'**
  String posTodayTotal(String amount);

  /// No description provided for @noProductsYet.
  ///
  /// In en, this message translates to:
  /// **'No products on the menu yet.'**
  String get noProductsYet;

  /// No description provided for @actionEditMenu.
  ///
  /// In en, this message translates to:
  /// **'Edit menu'**
  String get actionEditMenu;

  /// No description provided for @menuTitle.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menuTitle;

  /// No description provided for @menuSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Products, prices and categories'**
  String get menuSubtitle;

  /// No description provided for @addProductTitle.
  ///
  /// In en, this message translates to:
  /// **'New product'**
  String get addProductTitle;

  /// No description provided for @editProductTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProductTitle;

  /// No description provided for @productNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Product name'**
  String get productNameLabel;

  /// No description provided for @priceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get priceLabel;

  /// No description provided for @categoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryLabel;

  /// No description provided for @actionAddProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get actionAddProduct;

  /// No description provided for @addMenuCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'New menu category'**
  String get addMenuCategoryTitle;

  /// No description provided for @cardPayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Card payout received'**
  String get cardPayoutTitle;

  /// No description provided for @cardPayoutHint.
  ///
  /// In en, this message translates to:
  /// **'When the bank pays out your card sales. Enter what reached the bank and the fee they took.'**
  String get cardPayoutHint;

  /// No description provided for @cardPayoutReceived.
  ///
  /// In en, this message translates to:
  /// **'Received in the bank'**
  String get cardPayoutReceived;

  /// No description provided for @cardPayoutFee.
  ///
  /// In en, this message translates to:
  /// **'Fee taken'**
  String get cardPayoutFee;

  /// No description provided for @cardPayoutInto.
  ///
  /// In en, this message translates to:
  /// **'Into'**
  String get cardPayoutInto;

  /// No description provided for @cardPayoutSaved.
  ///
  /// In en, this message translates to:
  /// **'Card payout recorded.'**
  String get cardPayoutSaved;

  /// No description provided for @salesReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Sales report'**
  String get salesReportTitle;

  /// No description provided for @salesReportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Best sellers, busy days and how customers paid'**
  String get salesReportSubtitle;

  /// No description provided for @rpSalesCount.
  ///
  /// In en, this message translates to:
  /// **'Number of sales'**
  String get rpSalesCount;

  /// No description provided for @rpNetSales.
  ///
  /// In en, this message translates to:
  /// **'Sales after discounts'**
  String get rpNetSales;

  /// No description provided for @rpRefunds.
  ///
  /// In en, this message translates to:
  /// **'Refunds'**
  String get rpRefunds;

  /// No description provided for @rpKept.
  ///
  /// In en, this message translates to:
  /// **'Kept after refunds'**
  String get rpKept;

  /// No description provided for @rpAverage.
  ///
  /// In en, this message translates to:
  /// **'Average sale'**
  String get rpAverage;

  /// No description provided for @rpBestSellers.
  ///
  /// In en, this message translates to:
  /// **'Best sellers'**
  String get rpBestSellers;

  /// No description provided for @rpByDay.
  ///
  /// In en, this message translates to:
  /// **'By day'**
  String get rpByDay;

  /// No description provided for @rpByPayment.
  ///
  /// In en, this message translates to:
  /// **'How customers paid'**
  String get rpByPayment;

  /// No description provided for @rpByHour.
  ///
  /// In en, this message translates to:
  /// **'Busy hours'**
  String get rpByHour;

  /// No description provided for @rpQty.
  ///
  /// In en, this message translates to:
  /// **'{qty} sold'**
  String rpQty(int qty);

  /// No description provided for @rpNoSales.
  ///
  /// In en, this message translates to:
  /// **'No sales this month.'**
  String get rpNoSales;

  /// No description provided for @errorEmptySale.
  ///
  /// In en, this message translates to:
  /// **'Add something to the order first.'**
  String get errorEmptySale;

  /// No description provided for @errorSaleItems.
  ///
  /// In en, this message translates to:
  /// **'Something in the order is no longer on the menu. Refresh and try again.'**
  String get errorSaleItems;

  /// No description provided for @errorSaleDiscount.
  ///
  /// In en, this message translates to:
  /// **'The discount can\'t be more than the order.'**
  String get errorSaleDiscount;

  /// No description provided for @errorSalePayments.
  ///
  /// In en, this message translates to:
  /// **'The payments must add up to the total.'**
  String get errorSalePayments;

  /// No description provided for @errorSaleChanged.
  ///
  /// In en, this message translates to:
  /// **'This sale has already been cancelled or refunded.'**
  String get errorSaleChanged;

  /// No description provided for @errorNothingToRefund.
  ///
  /// In en, this message translates to:
  /// **'Nothing was paid for this sale.'**
  String get errorNothingToRefund;

  /// No description provided for @errorDateBeforeSale.
  ///
  /// In en, this message translates to:
  /// **'The date can\'t be before the sale.'**
  String get errorDateBeforeSale;

  /// No description provided for @errorNameTaken.
  ///
  /// In en, this message translates to:
  /// **'That name is already used.'**
  String get errorNameTaken;

  /// No description provided for @navStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get navStock;

  /// No description provided for @stockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock worth {amount}'**
  String stockValue(String amount);

  /// No description provided for @stockLowCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing running low} =1{1 item running low} other{{count} items running low}}'**
  String stockLowCount(int count);

  /// No description provided for @stockLowOnly.
  ///
  /// In en, this message translates to:
  /// **'Low only'**
  String get stockLowOnly;

  /// No description provided for @stockLowTag.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get stockLowTag;

  /// No description provided for @stockOwedSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Owed to suppliers: {amount}'**
  String stockOwedSuppliers(String amount);

  /// No description provided for @actionPaySupplier.
  ///
  /// In en, this message translates to:
  /// **'Pay supplier'**
  String get actionPaySupplier;

  /// No description provided for @supplierLabel.
  ///
  /// In en, this message translates to:
  /// **'Supplier'**
  String get supplierLabel;

  /// No description provided for @supplierHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Kedai Roti Ali'**
  String get supplierHint;

  /// No description provided for @actionBuyStock.
  ///
  /// In en, this message translates to:
  /// **'Buy stock'**
  String get actionBuyStock;

  /// No description provided for @actionStockCount.
  ///
  /// In en, this message translates to:
  /// **'Count stock'**
  String get actionStockCount;

  /// No description provided for @actionAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get actionAddItem;

  /// No description provided for @addItemTitle.
  ///
  /// In en, this message translates to:
  /// **'New stock item'**
  String get addItemTitle;

  /// No description provided for @editItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit stock item'**
  String get editItemTitle;

  /// No description provided for @itemNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get itemNameLabel;

  /// No description provided for @unitLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unitLabel;

  /// No description provided for @minLevelLabel.
  ///
  /// In en, this message translates to:
  /// **'Warn me when stock is at or below'**
  String get minLevelLabel;

  /// No description provided for @stockUnitName.
  ///
  /// In en, this message translates to:
  /// **'{unit, select, unit{unit} piece{pcs} pack{pack} kg{kg} g{g} l{L} ml{ml} other{unit}}'**
  String stockUnitName(String unit);

  /// No description provided for @onHand.
  ///
  /// In en, this message translates to:
  /// **'{qty} {unit} in stock'**
  String onHand(String qty, String unit);

  /// No description provided for @avgCostEach.
  ///
  /// In en, this message translates to:
  /// **'Average cost {amount} per {unit}'**
  String avgCostEach(String amount, String unit);

  /// No description provided for @actionRecordWaste.
  ///
  /// In en, this message translates to:
  /// **'Record waste'**
  String get actionRecordWaste;

  /// No description provided for @wasteQtyLabel.
  ///
  /// In en, this message translates to:
  /// **'How much was wasted'**
  String get wasteQtyLabel;

  /// No description provided for @wasteReasonExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get wasteReasonExpired;

  /// No description provided for @wasteReasonSpoiled.
  ///
  /// In en, this message translates to:
  /// **'Spoiled'**
  String get wasteReasonSpoiled;

  /// No description provided for @wasteReasonDropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get wasteReasonDropped;

  /// No description provided for @wasteSaved.
  ///
  /// In en, this message translates to:
  /// **'Waste recorded.'**
  String get wasteSaved;

  /// No description provided for @actionStartingStock.
  ///
  /// In en, this message translates to:
  /// **'Set starting stock'**
  String get actionStartingStock;

  /// No description provided for @startingStockHint.
  ///
  /// In en, this message translates to:
  /// **'Stock you already had before using BurgerBoss. It\'s recorded as capital you brought into the shop.'**
  String get startingStockHint;

  /// No description provided for @qtyLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get qtyLabel;

  /// No description provided for @unitCostLabel.
  ///
  /// In en, this message translates to:
  /// **'Cost per unit'**
  String get unitCostLabel;

  /// No description provided for @stockHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get stockHistory;

  /// No description provided for @movementKind.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, opening{Starting stock} purchase{Bought} sale{Sold} sale_void{Sale cancelled} waste{Wasted} other{Counted}}'**
  String movementKind(String kind);

  /// No description provided for @noStockItems.
  ///
  /// In en, this message translates to:
  /// **'No stock items yet.'**
  String get noStockItems;

  /// No description provided for @lineTotalCost.
  ///
  /// In en, this message translates to:
  /// **'Total paid for this item'**
  String get lineTotalCost;

  /// No description provided for @perUnit.
  ///
  /// In en, this message translates to:
  /// **'{amount} each'**
  String perUnit(String amount);

  /// No description provided for @owedToSupplier.
  ///
  /// In en, this message translates to:
  /// **'Owe supplier'**
  String get owedToSupplier;

  /// No description provided for @owedHint.
  ///
  /// In en, this message translates to:
  /// **'Saved as owed to the supplier. Pay it later from the Stock tab.'**
  String get owedHint;

  /// No description provided for @stockBoughtSaved.
  ///
  /// In en, this message translates to:
  /// **'Stock saved.'**
  String get stockBoughtSaved;

  /// No description provided for @countHint.
  ///
  /// In en, this message translates to:
  /// **'Enter what is on the shelf now. Leave an item empty to skip it.'**
  String get countHint;

  /// No description provided for @onRecordLabel.
  ///
  /// In en, this message translates to:
  /// **'On record: {qty}'**
  String onRecordLabel(String qty);

  /// No description provided for @countDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference: {value}'**
  String countDifference(String value);

  /// No description provided for @countSaved.
  ///
  /// In en, this message translates to:
  /// **'Stock count saved.'**
  String get countSaved;

  /// No description provided for @recipeTitle.
  ///
  /// In en, this message translates to:
  /// **'{name}: ingredients'**
  String recipeTitle(String name);

  /// No description provided for @recipeHint.
  ///
  /// In en, this message translates to:
  /// **'What goes into one, so stock and cost of sales update when it sells.'**
  String get recipeHint;

  /// No description provided for @recipeCost.
  ///
  /// In en, this message translates to:
  /// **'Cost to make one: {amount}'**
  String recipeCost(String amount);

  /// No description provided for @recipeMargin.
  ///
  /// In en, this message translates to:
  /// **'Profit per sale: {amount} ({percent}%)'**
  String recipeMargin(String amount, int percent);

  /// No description provided for @actionIngredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get actionIngredients;

  /// No description provided for @recipeSaved.
  ///
  /// In en, this message translates to:
  /// **'Ingredients saved.'**
  String get recipeSaved;

  /// No description provided for @errorEmptyPurchase.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item.'**
  String get errorEmptyPurchase;

  /// No description provided for @errorRecipe.
  ///
  /// In en, this message translates to:
  /// **'Check the ingredients and amounts.'**
  String get errorRecipe;

  /// No description provided for @errorItemHasMovements.
  ///
  /// In en, this message translates to:
  /// **'This item already has stock records, so its starting stock can\'t be set. Use Count stock instead.'**
  String get errorItemHasMovements;

  /// No description provided for @errorInventoryAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose an inventory account.'**
  String get errorInventoryAccount;

  /// No description provided for @roleManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get roleManager;

  /// No description provided for @roleCashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get roleCashier;

  /// No description provided for @roleInventoryStaff.
  ///
  /// In en, this message translates to:
  /// **'Inventory staff'**
  String get roleInventoryStaff;

  /// No description provided for @roleOwnerHint.
  ///
  /// In en, this message translates to:
  /// **'Everything, including people and settings'**
  String get roleOwnerHint;

  /// No description provided for @roleManagerHint.
  ///
  /// In en, this message translates to:
  /// **'Selling, spending, stock, menu and reports; can cancel sales'**
  String get roleManagerHint;

  /// No description provided for @roleAccountantHint.
  ///
  /// In en, this message translates to:
  /// **'Books, journal and closing, plus everything a manager can do'**
  String get roleAccountantHint;

  /// No description provided for @roleCashierHint.
  ///
  /// In en, this message translates to:
  /// **'Rings up sales only'**
  String get roleCashierHint;

  /// No description provided for @roleInventoryStaffHint.
  ///
  /// In en, this message translates to:
  /// **'Buys stock, records waste and counts stock'**
  String get roleInventoryStaffHint;

  /// No description provided for @roleViewerHint.
  ///
  /// In en, this message translates to:
  /// **'Can look but can\'t change anything'**
  String get roleViewerHint;

  /// No description provided for @membersTitle.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get membersTitle;

  /// No description provided for @membersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Who can use this shop, and what they can do'**
  String get membersSubtitle;

  /// No description provided for @actionInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite someone'**
  String get actionInvite;

  /// No description provided for @inviteRoleTitle.
  ///
  /// In en, this message translates to:
  /// **'What will they do?'**
  String get inviteRoleTitle;

  /// No description provided for @inviteCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get inviteCodeTitle;

  /// No description provided for @inviteCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Share this code. They register, choose Join a shop and enter it. They join as {role}. It works once, for 7 days.'**
  String inviteCodeHint(String role);

  /// No description provided for @openInvites.
  ///
  /// In en, this message translates to:
  /// **'Codes not used yet'**
  String get openInvites;

  /// No description provided for @inviteExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String inviteExpires(DateTime date);

  /// No description provided for @youLabel.
  ///
  /// In en, this message translates to:
  /// **'(you)'**
  String get youLabel;

  /// No description provided for @actionRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove from shop'**
  String get actionRemoveMember;

  /// No description provided for @removeMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {email}?'**
  String removeMemberTitle(String email);

  /// No description provided for @removeMemberMessage.
  ///
  /// In en, this message translates to:
  /// **'They will no longer be able to open this shop. Their past records stay.'**
  String get removeMemberMessage;

  /// No description provided for @actionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopy;

  /// No description provided for @copiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copiedLabel;

  /// No description provided for @joinShopTitle.
  ///
  /// In en, this message translates to:
  /// **'Join a shop'**
  String get joinShopTitle;

  /// No description provided for @joinShopHint.
  ///
  /// In en, this message translates to:
  /// **'Have an invite code from the shop owner? Enter it here.'**
  String get joinShopHint;

  /// No description provided for @inviteCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get inviteCodeLabel;

  /// No description provided for @actionJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get actionJoin;

  /// No description provided for @orCreateShop.
  ///
  /// In en, this message translates to:
  /// **'Or create your own shop:'**
  String get orCreateShop;

  /// No description provided for @errorInvalidInvite.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong, already used or expired.'**
  String get errorInvalidInvite;

  /// No description provided for @waitingOwnerTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the owner'**
  String get waitingOwnerTitle;

  /// No description provided for @waitingOwnerMessage.
  ///
  /// In en, this message translates to:
  /// **'The owner hasn\'t finished setting up this shop yet. Try again later.'**
  String get waitingOwnerMessage;

  /// No description provided for @auditTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get auditTitle;

  /// No description provided for @auditSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Who cancelled, refunded, changed prices or adjusted stock'**
  String get auditSubtitle;

  /// No description provided for @auditEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet.'**
  String get auditEmpty;

  /// No description provided for @auditAction.
  ///
  /// In en, this message translates to:
  /// **'{action, select, sale_voided{Sale cancelled} sale_refunded{Sale refunded} expense_voided{Expense cancelled} expense_paid{Bill paid} price_changed{Price changed} product_added{Product added} product_deactivated{Product switched off} stock_waste{Stock wasted} stock_count{Stock counted} stock_opening{Starting stock set} entry_reversed{Journal entry reversed} year_closed{Year closed} member_joined{Joined the shop} role_changed{Role changed} member_removed{Removed from the shop} account_added{Account added} account_changed{Account changed} account_deleted{Account deleted} payment_method_changed{Payment method changed} other{Change}}'**
  String auditAction(String action);

  /// No description provided for @auditBy.
  ///
  /// In en, this message translates to:
  /// **'by {email}'**
  String auditBy(String email);

  /// No description provided for @guidedTitle.
  ///
  /// In en, this message translates to:
  /// **'Guided entries'**
  String get guidedTitle;

  /// No description provided for @guidedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Common transactions with the debit and credit filled in'**
  String get guidedSubtitle;

  /// No description provided for @guidedName.
  ///
  /// In en, this message translates to:
  /// **'{t, select, buyEquipment{Buy equipment} takeLoan{Take a loan} repayLoan{Repay a loan} depreciation{Record depreciation} prepay{Pay in advance} usePrepaid{Use up an advance payment} other{Entry}}'**
  String guidedName(String t);

  /// No description provided for @guidedHint.
  ///
  /// In en, this message translates to:
  /// **'{t, select, buyEquipment{A griddle, fridge, furniture or vehicle the shop will use for years.} takeLoan{Money borrowed from a bank or someone else.} repayLoan{Part of a loan paid back, with any interest.} depreciation{Wear and tear on equipment for the period (an adjusting entry).} prepay{Rent or insurance paid before the months it covers.} usePrepaid{The part of an advance payment used up this period (an adjusting entry).} other{}}'**
  String guidedHint(String t);

  /// No description provided for @guidedDebitLabel.
  ///
  /// In en, this message translates to:
  /// **'{t, select, buyEquipment{What did you buy?} takeLoan{Money went into} repayLoan{Which loan?} depreciation{Expense account} prepay{Paid in advance for} usePrepaid{Used up as} other{Debit}}'**
  String guidedDebitLabel(String t);

  /// No description provided for @guidedCreditLabel.
  ///
  /// In en, this message translates to:
  /// **'{t, select, buyEquipment{Paid from} takeLoan{Which loan?} repayLoan{Paid from} depreciation{Wear and tear on} prepay{Paid from} usePrepaid{Taken from} other{Credit}}'**
  String guidedCreditLabel(String t);

  /// No description provided for @interestLabel.
  ///
  /// In en, this message translates to:
  /// **'Interest paid'**
  String get interestLabel;

  /// No description provided for @guidedNoAccounts.
  ///
  /// In en, this message translates to:
  /// **'No suitable account yet. Add one in Chart of Accounts first.'**
  String get guidedNoAccounts;

  /// No description provided for @accountPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get accountPendingTitle;

  /// No description provided for @accountPendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Your account is ready. An admin needs to approve it before you can use the app. Tap Refresh once they have.'**
  String get accountPendingMessage;

  /// No description provided for @accountDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Account disabled'**
  String get accountDisabledTitle;

  /// No description provided for @accountDisabledMessage.
  ///
  /// In en, this message translates to:
  /// **'An admin has disabled your account. Contact them if you think this is a mistake.'**
  String get accountDisabledMessage;

  /// No description provided for @accountDisabledReason.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String accountDisabledReason(String reason);

  /// No description provided for @accountLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check your account. Check your connection and try again.'**
  String get accountLoadFailed;

  /// No description provided for @actionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get actionRefresh;

  /// No description provided for @usersTitle.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get usersTitle;

  /// No description provided for @usersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Approve sign-ups and choose who can use the app'**
  String get usersSubtitle;

  /// No description provided for @userStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get userStatusPending;

  /// No description provided for @userStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get userStatusActive;

  /// No description provided for @userStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get userStatusDisabled;

  /// No description provided for @usersSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by email or name'**
  String get usersSearchHint;

  /// No description provided for @usersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No users here.'**
  String get usersEmpty;

  /// No description provided for @userNoShop.
  ///
  /// In en, this message translates to:
  /// **'No shop yet'**
  String get userNoShop;

  /// No description provided for @userSignedUp.
  ///
  /// In en, this message translates to:
  /// **'Signed up {date}'**
  String userSignedUp(String date);

  /// No description provided for @adminBadge.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminBadge;

  /// No description provided for @actionApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get actionApprove;

  /// No description provided for @actionDisableUser.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get actionDisableUser;

  /// No description provided for @actionEnableUser.
  ///
  /// In en, this message translates to:
  /// **'Enable again'**
  String get actionEnableUser;

  /// No description provided for @actionMakeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Make admin'**
  String get actionMakeAdmin;

  /// No description provided for @actionRemoveAdmin.
  ///
  /// In en, this message translates to:
  /// **'Remove admin'**
  String get actionRemoveAdmin;

  /// No description provided for @approveUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve {email}?'**
  String approveUserTitle(String email);

  /// No description provided for @approveUserMessage.
  ///
  /// In en, this message translates to:
  /// **'They can sign in and create or join a shop.'**
  String get approveUserMessage;

  /// No description provided for @disableUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Disable {email}?'**
  String disableUserTitle(String email);

  /// No description provided for @disableUserMessage.
  ///
  /// In en, this message translates to:
  /// **'They can still sign in, but won\'t see any shop data until you enable the account again.'**
  String get disableUserMessage;

  /// No description provided for @disableReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (shown to them)'**
  String get disableReasonLabel;

  /// No description provided for @enableUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable {email} again?'**
  String enableUserTitle(String email);

  /// No description provided for @makeAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Make {email} an admin?'**
  String makeAdminTitle(String email);

  /// No description provided for @makeAdminMessage.
  ///
  /// In en, this message translates to:
  /// **'Admins can approve, disable and manage every account.'**
  String get makeAdminMessage;

  /// No description provided for @removeAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove admin from {email}?'**
  String removeAdminTitle(String email);

  /// No description provided for @errorCannotChangeSelf.
  ///
  /// In en, this message translates to:
  /// **'You can\'t change your own account here. Ask another admin.'**
  String get errorCannotChangeSelf;

  /// No description provided for @errorAccountNotActive.
  ///
  /// In en, this message translates to:
  /// **'This account isn\'t approved yet.'**
  String get errorAccountNotActive;

  /// No description provided for @adminHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'What would you like to do?'**
  String get adminHomeTitle;

  /// No description provided for @adminApproveUsers.
  ///
  /// In en, this message translates to:
  /// **'Approve users'**
  String get adminApproveUsers;

  /// No description provided for @adminApproveUsersHint.
  ///
  /// In en, this message translates to:
  /// **'Approve or reject new sign-ups'**
  String get adminApproveUsersHint;

  /// No description provided for @adminEnterDashboard.
  ///
  /// In en, this message translates to:
  /// **'Enter dashboard'**
  String get adminEnterDashboard;

  /// No description provided for @adminEnterDashboardHint.
  ///
  /// In en, this message translates to:
  /// **'Use the accounting app as normal'**
  String get adminEnterDashboardHint;

  /// No description provided for @adminPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String adminPendingCount(String count);

  /// No description provided for @adminMenuTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin menu'**
  String get adminMenuTitle;

  /// No description provided for @adminMenuSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Go back to approving users or the dashboard'**
  String get adminMenuSubtitle;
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
      <String>['en', 'ms'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ms':
      return AppLocalizationsMs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
