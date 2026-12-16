// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'EazyAccounting';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get accountTitle => 'Account';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageLabel => 'Language';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionRetry => 'Retry';

  @override
  String get income => 'Income';

  @override
  String get expense => 'Expense';

  @override
  String get balance => 'Balance';

  @override
  String get transactions => 'Transactions';

  @override
  String greeting(String name) {
    return 'Hello, $name';
  }

  @override
  String transactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
      zero: 'No transactions',
    );
    return '$_temp0';
  }

  @override
  String amount(double value) {
    final intl.NumberFormat valueNumberFormat = intl.NumberFormat.currency(
        locale: localeName, symbol: 'RM ', decimalDigits: 2);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString';
  }

  @override
  String lastUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Last updated $dateString';
  }

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get actionOk => 'OK';

  @override
  String get errorTitle => 'Error';

  @override
  String get sessionExpiredTitle => 'Session expired';

  @override
  String get sessionExpiredMessage =>
      'Your session has expired. Please log in again.';

  @override
  String get chartOfAccountsTitle => 'Chart of Accounts';

  @override
  String get navAccounts => 'Accounts';

  @override
  String get profileTitle => 'Profile';

  @override
  String get loginTitle => 'Log in';

  @override
  String get loginSubtitle => 'Sign in to manage your company\'s books.';

  @override
  String get registerTitle => 'Create account';

  @override
  String get registerSubtitle => 'Register first, then set up your company.';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get actionLogin => 'Log in';

  @override
  String get actionRegister => 'Create account';

  @override
  String get actionLogout => 'Log out';

  @override
  String get noAccountPrompt => 'Don\'t have an account?';

  @override
  String get actionSignUp => 'Sign up';

  @override
  String get haveAccountPrompt => 'Already have an account?';

  @override
  String get checkEmailTitle => 'Confirm your email';

  @override
  String checkEmailMessage(String email) {
    return 'We sent a confirmation link to $email. Open it, then log in.';
  }

  @override
  String get validationRequired => 'This field is required';

  @override
  String get validationEmail => 'Enter a valid email';

  @override
  String get validationPasswordLength => 'Use at least 8 characters';

  @override
  String get validationPasswordMatch => 'Passwords do not match';

  @override
  String get validationAccountCode =>
      'Use 1–20 letters, digits, dots or dashes';

  @override
  String get errorInvalidCredentials => 'Incorrect email or password.';

  @override
  String get errorEmailNotConfirmed =>
      'Please confirm your email before logging in.';

  @override
  String get errorEmailTaken => 'An account with this email already exists.';

  @override
  String get errorWeakPassword =>
      'This password is too weak. Try a longer one.';

  @override
  String get errorTooManyAttempts =>
      'Too many attempts. Please wait a moment and try again.';

  @override
  String get errorNetwork => 'Can\'t reach the server. Check your connection.';

  @override
  String get errorNoPermission => 'You don\'t have permission to do this.';

  @override
  String get errorAlreadyHasCompany => 'Your account already has a company.';

  @override
  String get errorAccountCodeTaken => 'Another account already uses this code.';

  @override
  String get errorAccountInUse =>
      'This account is used in journal entries. Deactivate it instead.';

  @override
  String get companySetupTitle => 'Set up your company';

  @override
  String get companySetupSubtitle =>
      'We\'ll create a standard chart of accounts that you can edit later.';

  @override
  String get companyNameLabel => 'Company name';

  @override
  String get registrationNoLabel => 'Registration no.';

  @override
  String get fiscalYearStartLabel => 'Financial year starts in';

  @override
  String get actionCreateCompany => 'Create company';

  @override
  String get companyLoadFailed => 'Couldn\'t load your company.';

  @override
  String get accountTypeAsset => 'Assets';

  @override
  String get accountTypeLiability => 'Liabilities';

  @override
  String get accountTypeEquity => 'Equity';

  @override
  String get accountTypeRevenue => 'Revenue';

  @override
  String get accountTypeExpense => 'Expenses';

  @override
  String get balanceDebit => 'Debit';

  @override
  String get balanceCredit => 'Credit';

  @override
  String get contraLabel => 'Contra';

  @override
  String get contraAccountLabel => 'Contra account';

  @override
  String normalBalanceHint(String side) {
    return 'Normal balance: $side';
  }

  @override
  String get inactiveLabel => 'Inactive';

  @override
  String get showInactiveLabel => 'Show inactive';

  @override
  String get noResults => 'No matches.';

  @override
  String get searchHint => 'Search';

  @override
  String get searchAccountsHint => 'Search code or name';

  @override
  String get accountCodeLabel => 'Code';

  @override
  String get accountNameLabel => 'Account name';

  @override
  String get accountTypeLabel => 'Type';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get activeLabel => 'Active';

  @override
  String get addAccountTitle => 'New account';

  @override
  String get editAccountTitle => 'Edit account';

  @override
  String get actionAddAccount => 'Add account';

  @override
  String get actionDeactivate => 'Deactivate';

  @override
  String get actionActivate => 'Activate';

  @override
  String get deleteAccountTitle => 'Delete account?';

  @override
  String deleteAccountMessage(String code, String name) {
    return 'Delete $code $name? This can\'t be undone.';
  }

  @override
  String get accountSaved => 'Account saved';

  @override
  String get accountDeleted => 'Account deleted';

  @override
  String get noAccountsFound => 'No accounts match your search.';

  @override
  String accountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String get roleLabel => 'Role';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleAccountant => 'Accountant';

  @override
  String get roleViewer => 'Viewer';

  @override
  String get companyLabel => 'Company';

  @override
  String get viewOnlyNotice => 'You have view-only access.';

  @override
  String get languageSystem => 'Device default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMalay => 'Bahasa Melayu';

  @override
  String get journalTitle => 'General Journal';

  @override
  String get navJournal => 'Journal';

  @override
  String get filterAll => 'All';

  @override
  String get filterDrafts => 'Drafts';

  @override
  String get filterPosted => 'Posted';

  @override
  String get statusDraft => 'Draft';

  @override
  String get entryTypeGeneral => 'General';

  @override
  String get entryTypeAdjusting => 'Adjusting';

  @override
  String get entryTypeClosing => 'Closing';

  @override
  String get entryTypeReversing => 'Reversing';

  @override
  String reversedByLabel(String no) {
    return 'Reversed by $no';
  }

  @override
  String reversesLabel(String no) {
    return 'Reverses $no';
  }

  @override
  String get newEntryTitle => 'New journal entry';

  @override
  String get editEntryTitle => 'Edit draft';

  @override
  String get actionNewEntry => 'New entry';

  @override
  String get actionSaveDraft => 'Save draft';

  @override
  String get actionPost => 'Post';

  @override
  String get actionReverse => 'Reverse';

  @override
  String get actionAddLine => 'Add line';

  @override
  String get actionLoadMore => 'Load more';

  @override
  String get entryDateLabel => 'Date';

  @override
  String get entryTypeLabel => 'Entry type';

  @override
  String get referenceLabel => 'Reference';

  @override
  String get explanationLabel => 'Description';

  @override
  String get explanationHint => 'e.g. Owner invested cash into the business';

  @override
  String get journalLinesLabel => 'Lines';

  @override
  String get accountLabel => 'Account';

  @override
  String get selectAccountHint => 'Select account';

  @override
  String get totalLabel => 'Total';

  @override
  String differenceLabel(String amount) {
    return 'Out of balance by $amount';
  }

  @override
  String get balancedLabel => 'Balanced';

  @override
  String get postBlockerDescription => 'Add a description to post.';

  @override
  String get postBlockerIncompleteLine =>
      'Each line needs an account and either a debit or a credit.';

  @override
  String get postBlockerTooFewLines => 'Add at least two lines to post.';

  @override
  String get postBlockerUnbalanced =>
      'Total debits must equal total credits to post.';

  @override
  String get validationAmount => 'Invalid amount';

  @override
  String get postEntryTitle => 'Post this entry?';

  @override
  String get postEntryMessage =>
      'Posted entries can\'t be edited or deleted. To correct one later, reverse it.';

  @override
  String get deleteDraftTitle => 'Delete draft?';

  @override
  String get deleteDraftMessage => 'This draft will be removed.';

  @override
  String reverseEntryTitle(String no) {
    return 'Reverse $no?';
  }

  @override
  String reverseEntryMessage(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'A new entry with debits and credits swapped will be posted on $dateString.';
  }

  @override
  String get actionChangeDate => 'Change date';

  @override
  String get reversalDateHelp => 'Reversal date';

  @override
  String get entrySaved => 'Draft saved';

  @override
  String entryPosted(String no) {
    return 'Posted as $no';
  }

  @override
  String entryReversed(String no) {
    return 'Reversal posted as $no';
  }

  @override
  String get entryDeleted => 'Draft deleted';

  @override
  String get noEntries => 'No journal entries yet.';

  @override
  String get noEntriesHint => 'Record your first transaction with New entry.';

  @override
  String get errorEntryNotBalanced => 'Total debits must equal total credits.';

  @override
  String get errorEntryNeedsTwoLines => 'An entry needs at least two lines.';

  @override
  String get errorEntryAlreadyPosted =>
      'This entry is already posted and can\'t be changed.';

  @override
  String get errorEntryInactiveAccount =>
      'One of the accounts is inactive. Activate it or choose another account.';

  @override
  String get errorFiscalYearClosed =>
      'That date falls in a closed financial year.';

  @override
  String get errorEntryAlreadyReversed =>
      'This entry has already been reversed.';

  @override
  String get errorEntryNotReversible =>
      'Only posted general or adjusting entries can be reversed.';

  @override
  String get errorReversalBeforeOriginal =>
      'The reversal can\'t be dated before the original entry.';

  @override
  String get navReports => 'Reports';

  @override
  String get reportsTitle => 'Reports';

  @override
  String get ledgerTitle => 'General Ledger';

  @override
  String get ledgerSubtitle =>
      'Each account\'s posted entries with a running balance';

  @override
  String get trialBalanceTitle => 'Trial Balance';

  @override
  String get trialBalanceSubtitle =>
      'Every account\'s balance as at a date; debits must equal credits';

  @override
  String get fromDateLabel => 'From';

  @override
  String get toDateLabel => 'To';

  @override
  String get asOfDateLabel => 'As at';

  @override
  String asAtDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'As at $dateString';
  }

  @override
  String get entryNoLabel => 'Entry';

  @override
  String get balanceLabel => 'Balance';

  @override
  String get drShort => 'Dr';

  @override
  String get crShort => 'Cr';

  @override
  String get balanceBroughtForward => 'Balance b/f';

  @override
  String get balanceCarriedDown => 'Balance c/d';

  @override
  String get ledgerChooseAccount => 'Choose an account to see its ledger.';

  @override
  String get ledgerNoActivity => 'No posted entries in this period.';

  @override
  String get adjustedLabel => 'Adjusted';

  @override
  String get unadjustedLabel => 'Unadjusted';

  @override
  String get hideZeroBalancesLabel => 'Hide zero balances';

  @override
  String get trialBalanceEmpty => 'No posted entries up to this date.';

  @override
  String get trialBalanceAgrees => 'Totals agree';

  @override
  String trialBalanceDisagrees(String amount) {
    return 'Totals differ by $amount';
  }

  @override
  String get abnormalBalanceHint =>
      'Balance is on the opposite side to this account\'s normal balance';

  @override
  String get netProfit => 'Net profit';

  @override
  String get netLoss => 'Net loss';

  @override
  String get profitAndLossLabel => 'Profit and loss';

  @override
  String get financialPositionLabel => 'Financial position';

  @override
  String get accountingEquation => 'Assets = Liabilities + Equity + Net profit';

  @override
  String get recentEntriesTitle => 'Recent journal entries';

  @override
  String get noPostedEntries => 'No posted entries yet.';

  @override
  String get skipLoginSigningIn => 'Opening the app…';

  @override
  String get skipLoginNotice =>
      'Development mode: login is skipped and you are using an anonymous account.';

  @override
  String get anonymousUser => 'Anonymous user';

  @override
  String get errorAnonymousDisabled =>
      'Anonymous sign-ins are turned off in Supabase. Turn on \"Allow anonymous sign-ins\" under Authentication → Sign In / Providers, or set SKIP_LOGIN to false.';

  @override
  String get postClosingLabel => 'Post-closing';

  @override
  String get worksheetTitle => 'Worksheet';

  @override
  String get worksheetSubtitle =>
      '10-column worksheet from trial balance to balance sheet';

  @override
  String get statementsTitle => 'Financial Statements';

  @override
  String get statementsSubtitle =>
      'Profit or loss, changes in equity, financial position and cash flows';

  @override
  String get closingTitle => 'Year-End Closing';

  @override
  String get closingSubtitle =>
      'Close revenue, expenses and drawings to capital, then lock the year';

  @override
  String get fiscalYearLabel => 'Financial year';

  @override
  String fiscalYearRange(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString – $endString';
  }

  @override
  String get closedTag => 'Closed';

  @override
  String yearClosedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Closed on $dateString';
  }

  @override
  String get wsTrialBalance => 'Trial balance';

  @override
  String get wsAdjustments => 'Adjustments';

  @override
  String get wsAdjustedTrialBalance => 'Adjusted trial balance';

  @override
  String get wsIncomeStatement => 'Income statement';

  @override
  String get wsBalanceSheet => 'Balance sheet';

  @override
  String get worksheetBalances => 'All columns agree';

  @override
  String get worksheetUnbalanced => 'Columns do not agree';

  @override
  String get worksheetEmpty => 'No posted entries in this financial year yet.';

  @override
  String get incomeStatementTitle => 'Statement of Profit or Loss';

  @override
  String get changesInEquityTitle => 'Statement of Changes in Equity';

  @override
  String get financialPositionTitle => 'Statement of Financial Position';

  @override
  String forPeriodEnded(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'For the period ended $dateString';
  }

  @override
  String get totalRevenue => 'Total revenue';

  @override
  String get totalExpenses => 'Total expenses';

  @override
  String get openingCapital => 'Capital at start of period';

  @override
  String get capitalIntroduced => 'Add: Capital introduced';

  @override
  String get addNetProfit => 'Add: Net profit';

  @override
  String get lessNetLoss => 'Less: Net loss';

  @override
  String get lessDrawings => 'Less: Drawings';

  @override
  String get closingCapital => 'Capital at end of period';

  @override
  String get totalAssets => 'Total assets';

  @override
  String get totalLiabilities => 'Total liabilities';

  @override
  String get ownersEquity => 'Owner\'s equity';

  @override
  String get totalLiabilitiesEquity => 'Total liabilities and equity';

  @override
  String get statementBalances => 'Assets = Liabilities + Equity';

  @override
  String statementUnbalanced(String amount) {
    return 'Assets and liabilities + equity differ by $amount';
  }

  @override
  String get closingNoOpenYear => 'No open financial year with posted entries.';

  @override
  String get closingCapitalAccount => 'Capital account';

  @override
  String get closingIncomeSummaryAccount => 'Income Summary account';

  @override
  String closingStepsTitle(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Closing entries to post on $dateString';
  }

  @override
  String get closingStep1 => 'Close revenue accounts to Income Summary';

  @override
  String get closingStep2 => 'Close expense accounts to Income Summary';

  @override
  String get closingStep3 => 'Close Income Summary to Capital';

  @override
  String get closingStep4 => 'Close Drawings to Capital';

  @override
  String get capitalAfterClosing => 'Capital after closing';

  @override
  String get actionCloseYear => 'Close financial year';

  @override
  String get closeYearConfirmTitle => 'Close this financial year?';

  @override
  String closeYearConfirmMessage(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return 'This posts the closing entries and locks $startString – $endString. Nothing can be posted into this year afterwards, and it can\'t be undone.';
  }

  @override
  String get yearClosed => 'Financial year closed';

  @override
  String get actionViewPostClosingTb => 'View post-closing trial balance';

  @override
  String get errorEarlierYearOpen => 'Close the earlier financial year first.';

  @override
  String get errorDraftsInYear =>
      'Post or delete the draft entries dated in this year first.';

  @override
  String get errorInvalidClosingAccounts =>
      'Choose two different equity accounts with a credit normal balance for Capital and Income Summary.';

  @override
  String get optional => 'optional';

  @override
  String get actionExportPdf => 'Export PDF';

  @override
  String lessItem(String name) {
    return 'Less: $name';
  }

  @override
  String get netRevenue => 'Net revenue';

  @override
  String get lessCostOfSales => 'Less: Cost of sales';

  @override
  String get grossProfit => 'Gross profit';

  @override
  String get grossLoss => 'Gross loss';

  @override
  String get addOtherIncome => 'Add: Other income';

  @override
  String get totalOtherIncome => 'Total other income';

  @override
  String get lessExpenses => 'Less: Expenses';

  @override
  String get profitForPeriod => 'Profit for the period';

  @override
  String get lossForPeriod => 'Loss for the period';

  @override
  String get assetsHeading => 'ASSETS';

  @override
  String get nonCurrentAssets => 'Non-current assets';

  @override
  String get totalNonCurrentAssets => 'Total non-current assets';

  @override
  String get currentAssets => 'Current assets';

  @override
  String get totalCurrentAssets => 'Total current assets';

  @override
  String get equityAndLiabilitiesHeading => 'EQUITY AND LIABILITIES';

  @override
  String get equityHeading => 'Equity';

  @override
  String get capitalLine => 'Capital';

  @override
  String get closingEquity => 'Closing equity';

  @override
  String get nonCurrentLiabilities => 'Non-current liabilities';

  @override
  String get totalNonCurrentLiabilities => 'Total non-current liabilities';

  @override
  String get currentLiabilities => 'Current liabilities';

  @override
  String get totalCurrentLiabilities => 'Total current liabilities';

  @override
  String get cashFlowTitle => 'Statement of Cash Flows';

  @override
  String get cfOperating => 'Cash flows from operating activities';

  @override
  String get cfCustomers => 'Cash received from customers';

  @override
  String get cfSuppliers => 'Cash paid to suppliers and employees';

  @override
  String get cfOtherOperating => 'Other operating cash flows';

  @override
  String get cfNetOperating => 'Net cash from / (used in) operating activities';

  @override
  String get cfInvesting => 'Cash flows from investing activities';

  @override
  String get cfNetInvesting => 'Net cash from / (used in) investing activities';

  @override
  String get cfFinancing => 'Cash flows from financing activities';

  @override
  String get cfNetFinancing => 'Net cash from / (used in) financing activities';

  @override
  String get cfNetChange => 'Net increase / (decrease) in cash';

  @override
  String get cfOpening => 'Opening cash and cash equivalents';

  @override
  String get cfClosing => 'Closing cash and cash equivalents';

  @override
  String get cfReconciles => 'Agrees with the cash balance in the ledger';

  @override
  String cfNotReconciled(String amount) {
    return 'Differs from the cash balance in the ledger by $amount';
  }

  @override
  String get ledgerViewRunning => 'Running balance';

  @override
  String get ledgerViewTAccount => 'T-account';

  @override
  String get sundries => 'Sundries';

  @override
  String get balanceBd => 'Balance b/d';

  @override
  String get balanceCd => 'Balance c/d';

  @override
  String get particularsLabel => 'Particulars';

  @override
  String get folioLabel => 'Folio';

  @override
  String get amountLabel => 'Amount';

  @override
  String get accountGroupLabel => 'Group';

  @override
  String get actionPickFromList => 'Pick from the account list';

  @override
  String get templatePickerTitle => 'Account list';

  @override
  String get templateSearchHint => 'Search, e.g. rent, gas, equipment';

  @override
  String get templateNoMatch =>
      'No account matches. Close this list and type your own.';

  @override
  String get isCashLabel => 'Counts as cash';

  @override
  String get isCashHint => 'Shown in the statement of cash flows';

  @override
  String get systemTag => 'Used by app';

  @override
  String get cashTag => 'Cash';

  @override
  String get systemAccountNotice =>
      'The app posts to this account automatically, so its group can\'t change and it can\'t be deleted or deactivated. You can still rename it.';

  @override
  String get errorSystemAccount =>
      'The app uses this account, so it can\'t be deleted, deactivated or moved to another group.';

  @override
  String get accountSubtypeCurrentAsset => 'Current assets';

  @override
  String get accountSectionCurrentAsset => 'Cash, stock and money owed to you';

  @override
  String get accountSubtypeNonCurrentAsset => 'Non-current assets';

  @override
  String get accountSectionNonCurrentAsset =>
      'Equipment, furniture and vehicles';

  @override
  String get accountSubtypeIntangibleAsset => 'Intangible assets';

  @override
  String get accountSectionIntangibleAsset => 'Brand, software and licences';

  @override
  String get accountSubtypeLongTermInvestment => 'Financial assets';

  @override
  String get accountSectionLongTermInvestment => 'Long-term investments';

  @override
  String get accountSubtypeCurrentLiability => 'Current liabilities';

  @override
  String get accountSectionCurrentLiability =>
      'Bills and debts due within a year';

  @override
  String get accountSubtypeNonCurrentLiability => 'Non-current liabilities';

  @override
  String get accountSectionNonCurrentLiability => 'Long-term loans';

  @override
  String get accountSubtypeCapital => 'Capital';

  @override
  String get accountSectionCapital => 'Owner\'s money in the business';

  @override
  String get accountSubtypeDrawings => 'Drawings';

  @override
  String get accountSectionDrawings => 'Money the owner took out';

  @override
  String get accountSubtypeIncomeSummary => 'Income summary';

  @override
  String get accountSectionIncomeSummary => 'Year-end closing';

  @override
  String get accountSubtypeShareCapital => 'Share capital';

  @override
  String get accountSectionShareCapital => 'Shares';

  @override
  String get accountSubtypeReserve => 'Reserves';

  @override
  String get accountSectionReserve => 'Reserves';

  @override
  String get accountSubtypeRetainedEarnings => 'Retained earnings';

  @override
  String get accountSectionRetainedEarnings => 'Profits kept in the business';

  @override
  String get accountSubtypeDividends => 'Dividends';

  @override
  String get accountSectionDividends => 'Dividends paid to owners';

  @override
  String get accountSubtypeSales => 'Sales';

  @override
  String get accountSectionSales => 'Money from selling food and drinks';

  @override
  String get accountSubtypeSalesContra => 'Sales returns and discounts';

  @override
  String get accountSectionSalesContra => 'Refunds and discounts given';

  @override
  String get accountSubtypeOtherIncome => 'Other income';

  @override
  String get accountSectionOtherIncome => 'Other money coming in';

  @override
  String get accountSubtypeCostOfSales => 'Cost of sales';

  @override
  String get accountSectionCostOfSales => 'Cost of the food sold';

  @override
  String get accountSubtypeOperatingExpense => 'Operating expenses';

  @override
  String get accountSectionOperatingExpense => 'Running costs';

  @override
  String get accountSubtypeFinanceCost => 'Finance costs';

  @override
  String get accountSectionFinanceCost => 'Loan interest';

  @override
  String get accountSubtypeTaxExpense => 'Tax expense';

  @override
  String get accountSectionTaxExpense => 'Tax';

  @override
  String get navHome => 'Home';

  @override
  String get navBooks => 'Books';

  @override
  String get navMore => 'More';

  @override
  String get booksTitle => 'Books';

  @override
  String get journalHubSubtitle => 'Every entry, written by you or by the app';

  @override
  String get chartHubSubtitle => 'The list of accounts the shop uses';

  @override
  String get moreTitle => 'More';

  @override
  String get profileSubtitle => 'Language, your account and sign out';

  @override
  String get reportsShopSection => 'Shop reports';

  @override
  String get reportsAccountantSection => 'For your accountant';

  @override
  String get reportPlSubtitle => 'Is the shop making money?';

  @override
  String get reportFpSubtitle => 'What the shop owns and owes';

  @override
  String get reportCfSubtitle => 'Where the cash came from and where it went';

  @override
  String get reportEquitySubtitle => 'How your capital changed';

  @override
  String get homeCashTitle => 'Money you have now';

  @override
  String get homeSalesToday => 'Sales today';

  @override
  String homeYesterday(String amount) {
    return 'Yesterday: $amount';
  }

  @override
  String get homeThisMonth => 'This month';

  @override
  String get homeMonthSales => 'Sales';

  @override
  String get homeMonthCosts => 'Costs';

  @override
  String get homeMonthProfit => 'Profit (estimate)';

  @override
  String get homeMonthLoss => 'Loss (estimate)';

  @override
  String get homeProfitNote =>
      'Sales less the cost of food sold and running costs. The Profit or Loss report has the final figures.';

  @override
  String get homeQuickActions => 'Quick actions';

  @override
  String get actionOwnerIn => 'Owner put money in';

  @override
  String get actionOwnerOut => 'Owner took money out';

  @override
  String get entrySourceManual => 'Journal entry';

  @override
  String get entrySourceOpening => 'Opening balances';

  @override
  String get entrySourceOwner => 'Owner money';

  @override
  String get entrySourceSale => 'Sale';

  @override
  String get entrySourceSaleCogs => 'Cost of food sold';

  @override
  String get entrySourceExpense => 'Expense';

  @override
  String get entrySourceStockPurchase => 'Stock bought';

  @override
  String get entrySourceStockAdjustment => 'Stock adjustment';

  @override
  String get accountingEntryTitle => 'Accounting entry';

  @override
  String get accountingEntryHint => 'What this records in the books';

  @override
  String get onboardingTitle => 'Set up your shop';

  @override
  String onboardingStepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get onboardingPaymentsTitle => 'How do customers pay?';

  @override
  String get onboardingPaymentsHint =>
      'Cash is always on. You can change the rest later in More → Payment methods.';

  @override
  String get paymentKindCash => 'Cash';

  @override
  String get paymentKindDuitnow => 'DuitNow QR';

  @override
  String get paymentKindCard => 'Card';

  @override
  String get paymentKindBank => 'Bank transfer';

  @override
  String get paymentKindEwallet => 'E-wallet';

  @override
  String get onboardingMoneyTitle => 'How much money does the shop have today?';

  @override
  String get onboardingMoneyHint =>
      'Count the cash drawer and check the shop\'s bank balance. Leave empty if none.';

  @override
  String get openingCashDrawer => 'Cash in the drawer';

  @override
  String get openingBank => 'Money in the bank';

  @override
  String get onboardingOwnedTitle => 'What does the shop already own?';

  @override
  String get onboardingOwnedHint =>
      'Roughly what each is worth today. Skip anything the shop doesn\'t have.';

  @override
  String get openingStock => 'Ingredients and packaging in stock';

  @override
  String get openingKitchen => 'Kitchen equipment (griddle, fryer, fridge)';

  @override
  String get openingFurniture => 'Tables, chairs and signboard';

  @override
  String get openingVehicles => 'Motorcycle or van';

  @override
  String get openingPos => 'POS, tablet or printer';

  @override
  String get openingRenovation => 'Shop renovation';

  @override
  String get onboardingOwedTitle => 'Does the shop owe anyone money?';

  @override
  String get onboardingOwedHint =>
      'Unpaid supplier bills and loans. Leave empty if none.';

  @override
  String get openingSuppliers => 'Unpaid supplier bills';

  @override
  String get openingShortLoan => 'Loans to repay within a year';

  @override
  String get openingBankLoan => 'Long-term bank loan';

  @override
  String get onboardingSummaryTitle => 'Your starting position';

  @override
  String get onboardingHas => 'The shop has';

  @override
  String get onboardingOwes => 'The shop owes';

  @override
  String get onboardingCapital => 'Your capital (what you\'ve put in)';

  @override
  String get onboardingCapitalNegative =>
      'The shop owes more than it has, so your capital starts below zero.';

  @override
  String get onboardingDateLabel => 'Starting date';

  @override
  String get actionNext => 'Next';

  @override
  String get actionBack => 'Back';

  @override
  String get actionFinishSetup => 'Start using BurgerBoss';

  @override
  String get errorAlreadyOnboarded => 'This shop is already set up.';

  @override
  String get errorPaymentAccount =>
      'Choose a cash, bank or card settlement account.';

  @override
  String get ownerMoneyInHint =>
      'Your own money going into the shop, e.g. to buy equipment or top up the bank.';

  @override
  String get ownerMoneyOutHint =>
      'Money you take from the shop for personal use. It isn\'t a shop expense.';

  @override
  String get ownerMoneyIntoLabel => 'Put into';

  @override
  String get ownerMoneyFromLabel => 'Taken from';

  @override
  String get noteLabel => 'Note';

  @override
  String ownerMoneyInSaved(String amount) {
    return 'Saved. RM $amount put into the shop.';
  }

  @override
  String ownerMoneyOutSaved(String amount) {
    return 'Saved. RM $amount taken out of the shop.';
  }

  @override
  String get paymentMethodsTitle => 'Payment methods';

  @override
  String get paymentMethodsSubtitle =>
      'How customers pay and where the money goes';

  @override
  String get paymentLandsIn => 'Money goes to';

  @override
  String get navSpend => 'Spend';

  @override
  String get spendTitle => 'Spending';

  @override
  String get actionRecordExpense => 'Record expense';

  @override
  String get expenseWhatFor => 'What was it for?';

  @override
  String get expensePaidFrom => 'Paid from';

  @override
  String get expenseNotPaidYet => 'Not paid yet';

  @override
  String get expenseNotPaidHint =>
      'Saved as a bill to pay later. Find it under Bills not paid yet.';

  @override
  String get expensePayee => 'Paid to';

  @override
  String get expensePayeeHint => 'e.g. TNB, landlord, supplier';

  @override
  String get receiptLabel => 'Receipt photo';

  @override
  String get actionTakePhoto => 'Take photo';

  @override
  String get actionChoosePhoto => 'Choose photo';

  @override
  String get actionRemove => 'Remove';

  @override
  String get actionViewReceipt => 'View receipt';

  @override
  String expenseSaved(String amount) {
    return 'Saved. RM $amount spent.';
  }

  @override
  String expenseBillSaved(String amount) {
    return 'Saved. RM $amount bill to pay later.';
  }

  @override
  String spendInMonth(String month) {
    return 'Spent in $month';
  }

  @override
  String get spendByCategory => 'By category';

  @override
  String get spendUnpaidTitle => 'Bills not paid yet';

  @override
  String spendUnpaidTotal(String amount) {
    return '$amount to pay';
  }

  @override
  String get spendHistory => 'Every expense this month';

  @override
  String get spendEmpty => 'No spending recorded this month.';

  @override
  String expenseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expenses',
      one: '1 expense',
    );
    return '$_temp0';
  }

  @override
  String get statusUnpaid => 'Not paid';

  @override
  String get statusVoided => 'Cancelled';

  @override
  String get statusPaid => 'Paid';

  @override
  String get actionPayNow => 'Pay now';

  @override
  String get payBillTitle => 'Pay this bill';

  @override
  String get actionCancelExpense => 'Cancel expense';

  @override
  String get cancelExpenseTitle => 'Cancel this expense?';

  @override
  String get cancelExpenseMessage =>
      'Use this for a mistake. The expense stays in the history marked cancelled, and the books are corrected.';

  @override
  String get reasonLabel => 'Reason';

  @override
  String get actionConfirm => 'Confirm';

  @override
  String expensePaidOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Paid $dateString';
  }

  @override
  String expenseCancelledBecause(String reason) {
    return 'Cancelled: $reason';
  }

  @override
  String get errorReceiptUpload =>
      'The receipt photo couldn\'t be uploaded. Check your connection and try again.';

  @override
  String get errorExpenseCategory => 'Choose what the expense was for.';

  @override
  String get errorExpenseChanged =>
      'This expense has already changed. Pull down to refresh.';

  @override
  String get errorDateBeforeExpense =>
      'The date can\'t be before the expense date.';

  @override
  String get errorCategoryNameTaken =>
      'A category with this name already exists.';

  @override
  String get expenseCategoriesTitle => 'Expense categories';

  @override
  String get expenseCategoriesSubtitle =>
      'What you spend on, and the account each one is recorded in';

  @override
  String get addCategoryTitle => 'New category';

  @override
  String get editCategoryTitle => 'Edit category';

  @override
  String get categoryNameLabel => 'Name';

  @override
  String get categoryAccountLabel => 'Recorded in account';

  @override
  String get actionAddCategory => 'Add category';

  @override
  String get spendingReportTitle => 'Spending by category';

  @override
  String get spendingReportSubtitle => 'Where the money went, month by month';

  @override
  String expenseCategoryName(String key) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'rent': 'Rent',
        'electricity': 'Electricity',
        'water': 'Water',
        'gas': 'Cooking gas',
        'internet': 'Internet and phone',
        'wages': 'Staff wages',
        'salaries': 'Staff salaries',
        'packaging': 'Packaging',
        'repairs': 'Repairs',
        'cleaning': 'Cleaning',
        'marketing': 'Advertising',
        'delivery': 'Delivery',
        'commission': 'Delivery app commission',
        'card_fees': 'Card and QR fees',
        'bank_charges': 'Bank charges',
        'licences': 'Licences and permits',
        'insurance': 'Insurance',
        'other': 'Other',
      },
    );
    return '$_temp0';
  }

  @override
  String get navSell => 'Sell';

  @override
  String get posNewSale => 'New sale';

  @override
  String get posToday => 'Today\'s sales';

  @override
  String get allCategories => 'All';

  @override
  String productCategoryName(String key) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'burgers': 'Burgers',
        'sides': 'Sides',
        'drinks': 'Drinks',
        'add_ons': 'Add-ons',
        'other': 'Other',
      },
    );
    return '$_temp0';
  }

  @override
  String cartItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String actionCharge(String amount) {
    return 'Charge $amount';
  }

  @override
  String get cartTitle => 'Order';

  @override
  String get discountLabel => 'Discount';

  @override
  String get subtotalLabel => 'Subtotal';

  @override
  String get actionClearCart => 'Clear';

  @override
  String get checkoutTitle => 'Payment';

  @override
  String get payWith => 'Paid with';

  @override
  String get actionSplitPayment => 'Split payment';

  @override
  String remainingLabel(String amount) {
    return 'Still to pay: $amount';
  }

  @override
  String overpaidLabel(String amount) {
    return 'Over by $amount';
  }

  @override
  String get cashGivenLabel => 'Cash given by customer';

  @override
  String changeLabel(String amount) {
    return 'Change to give: $amount';
  }

  @override
  String get actionCompleteSale => 'Complete sale';

  @override
  String saleDoneTitle(int no) {
    return 'Sale #$no done';
  }

  @override
  String saleNo(int no) {
    return 'Sale #$no';
  }

  @override
  String get saleStatusRefunded => 'Refunded';

  @override
  String get actionVoidSale => 'Cancel sale';

  @override
  String get voidSaleTitle => 'Cancel this sale?';

  @override
  String get voidSaleMessage =>
      'For a sale recorded by mistake. It stays in the list marked cancelled, and the books are corrected.';

  @override
  String get actionRefundSale => 'Refund';

  @override
  String get refundTitle => 'Refund this sale?';

  @override
  String refundMessage(String amount) {
    return 'The customer gets $amount back. It is recorded as a sales return.';
  }

  @override
  String get refundFrom => 'Money given back from';

  @override
  String get posTodayEmpty => 'No sales yet today.';

  @override
  String posTodayTotal(String amount) {
    return 'Today so far: $amount';
  }

  @override
  String get noProductsYet => 'No products on the menu yet.';

  @override
  String get actionEditMenu => 'Edit menu';

  @override
  String get menuTitle => 'Menu';

  @override
  String get menuSubtitle => 'Products, prices and categories';

  @override
  String get addProductTitle => 'New product';

  @override
  String get editProductTitle => 'Edit product';

  @override
  String get productNameLabel => 'Product name';

  @override
  String get priceLabel => 'Price';

  @override
  String get categoryLabel => 'Category';

  @override
  String get actionAddProduct => 'Add product';

  @override
  String get addMenuCategoryTitle => 'New menu category';

  @override
  String get cardPayoutTitle => 'Card payout received';

  @override
  String get cardPayoutHint =>
      'When the bank pays out your card sales. Enter what reached the bank and the fee they took.';

  @override
  String get cardPayoutReceived => 'Received in the bank';

  @override
  String get cardPayoutFee => 'Fee taken';

  @override
  String get cardPayoutInto => 'Into';

  @override
  String get cardPayoutSaved => 'Card payout recorded.';

  @override
  String get salesReportTitle => 'Sales report';

  @override
  String get salesReportSubtitle =>
      'Best sellers, busy days and how customers paid';

  @override
  String get rpSalesCount => 'Number of sales';

  @override
  String get rpNetSales => 'Sales after discounts';

  @override
  String get rpRefunds => 'Refunds';

  @override
  String get rpKept => 'Kept after refunds';

  @override
  String get rpAverage => 'Average sale';

  @override
  String get rpBestSellers => 'Best sellers';

  @override
  String get rpByDay => 'By day';

  @override
  String get rpByPayment => 'How customers paid';

  @override
  String get rpByHour => 'Busy hours';

  @override
  String rpQty(int qty) {
    return '$qty sold';
  }

  @override
  String get rpNoSales => 'No sales this month.';

  @override
  String get errorEmptySale => 'Add something to the order first.';

  @override
  String get errorSaleItems =>
      'Something in the order is no longer on the menu. Refresh and try again.';

  @override
  String get errorSaleDiscount => 'The discount can\'t be more than the order.';

  @override
  String get errorSalePayments => 'The payments must add up to the total.';

  @override
  String get errorSaleChanged =>
      'This sale has already been cancelled or refunded.';

  @override
  String get errorNothingToRefund => 'Nothing was paid for this sale.';

  @override
  String get errorDateBeforeSale => 'The date can\'t be before the sale.';

  @override
  String get errorNameTaken => 'That name is already used.';

  @override
  String get navStock => 'Stock';

  @override
  String stockValue(String amount) {
    return 'Stock worth $amount';
  }

  @override
  String stockLowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items running low',
      one: '1 item running low',
      zero: 'Nothing running low',
    );
    return '$_temp0';
  }

  @override
  String get stockLowOnly => 'Low only';

  @override
  String get stockLowTag => 'Low';

  @override
  String stockOwedSuppliers(String amount) {
    return 'Owed to suppliers: $amount';
  }

  @override
  String get actionPaySupplier => 'Pay supplier';

  @override
  String get supplierLabel => 'Supplier';

  @override
  String get supplierHint => 'e.g. Kedai Roti Ali';

  @override
  String get actionBuyStock => 'Buy stock';

  @override
  String get actionStockCount => 'Count stock';

  @override
  String get actionAddItem => 'Add item';

  @override
  String get addItemTitle => 'New stock item';

  @override
  String get editItemTitle => 'Edit stock item';

  @override
  String get itemNameLabel => 'Item name';

  @override
  String get unitLabel => 'Unit';

  @override
  String get minLevelLabel => 'Warn me when stock is at or below';

  @override
  String stockUnitName(String unit) {
    String _temp0 = intl.Intl.selectLogic(
      unit,
      {
        'unit': 'unit',
        'piece': 'pcs',
        'pack': 'pack',
        'kg': 'kg',
        'g': 'g',
        'l': 'L',
        'ml': 'ml',
        'other': 'unit',
      },
    );
    return '$_temp0';
  }

  @override
  String onHand(String qty, String unit) {
    return '$qty $unit in stock';
  }

  @override
  String avgCostEach(String amount, String unit) {
    return 'Average cost $amount per $unit';
  }

  @override
  String get actionRecordWaste => 'Record waste';

  @override
  String get wasteQtyLabel => 'How much was wasted';

  @override
  String get wasteReasonExpired => 'Expired';

  @override
  String get wasteReasonSpoiled => 'Spoiled';

  @override
  String get wasteReasonDropped => 'Dropped';

  @override
  String get wasteSaved => 'Waste recorded.';

  @override
  String get actionStartingStock => 'Set starting stock';

  @override
  String get startingStockHint =>
      'Stock you already had before using BurgerBoss. It\'s recorded as capital you brought into the shop.';

  @override
  String get qtyLabel => 'Quantity';

  @override
  String get unitCostLabel => 'Cost per unit';

  @override
  String get stockHistory => 'History';

  @override
  String movementKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'opening': 'Starting stock',
        'purchase': 'Bought',
        'sale': 'Sold',
        'sale_void': 'Sale cancelled',
        'waste': 'Wasted',
        'other': 'Counted',
      },
    );
    return '$_temp0';
  }

  @override
  String get noStockItems => 'No stock items yet.';

  @override
  String get lineTotalCost => 'Total paid for this item';

  @override
  String perUnit(String amount) {
    return '$amount each';
  }

  @override
  String get owedToSupplier => 'Owe supplier';

  @override
  String get owedHint =>
      'Saved as owed to the supplier. Pay it later from the Stock tab.';

  @override
  String get stockBoughtSaved => 'Stock saved.';

  @override
  String get countHint =>
      'Enter what is on the shelf now. Leave an item empty to skip it.';

  @override
  String onRecordLabel(String qty) {
    return 'On record: $qty';
  }

  @override
  String countDifference(String value) {
    return 'Difference: $value';
  }

  @override
  String get countSaved => 'Stock count saved.';

  @override
  String recipeTitle(String name) {
    return '$name: ingredients';
  }

  @override
  String get recipeHint =>
      'What goes into one, so stock and cost of sales update when it sells.';

  @override
  String recipeCost(String amount) {
    return 'Cost to make one: $amount';
  }

  @override
  String recipeMargin(String amount, int percent) {
    return 'Profit per sale: $amount ($percent%)';
  }

  @override
  String get actionIngredients => 'Ingredients';

  @override
  String get recipeSaved => 'Ingredients saved.';

  @override
  String get errorEmptyPurchase => 'Add at least one item.';

  @override
  String get errorRecipe => 'Check the ingredients and amounts.';

  @override
  String get errorItemHasMovements =>
      'This item already has stock records, so its starting stock can\'t be set. Use Count stock instead.';

  @override
  String get errorInventoryAccount => 'Choose an inventory account.';

  @override
  String get roleManager => 'Manager';

  @override
  String get roleCashier => 'Cashier';

  @override
  String get roleInventoryStaff => 'Inventory staff';

  @override
  String get roleOwnerHint => 'Everything, including people and settings';

  @override
  String get roleManagerHint =>
      'Selling, spending, stock, menu and reports; can cancel sales';

  @override
  String get roleAccountantHint =>
      'Books, journal and closing, plus everything a manager can do';

  @override
  String get roleCashierHint => 'Rings up sales only';

  @override
  String get roleInventoryStaffHint =>
      'Buys stock, records waste and counts stock';

  @override
  String get roleViewerHint => 'Can look but can\'t change anything';

  @override
  String get membersTitle => 'People';

  @override
  String get membersSubtitle => 'Who can use this shop, and what they can do';

  @override
  String get actionInvite => 'Invite someone';

  @override
  String get inviteRoleTitle => 'What will they do?';

  @override
  String get inviteCodeTitle => 'Invite code';

  @override
  String inviteCodeHint(String role) {
    return 'Share this code. They register, choose Join a shop and enter it. They join as $role. It works once, for 7 days.';
  }

  @override
  String get openInvites => 'Codes not used yet';

  @override
  String inviteExpires(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Expires $dateString';
  }

  @override
  String get youLabel => '(you)';

  @override
  String get actionRemoveMember => 'Remove from shop';

  @override
  String removeMemberTitle(String email) {
    return 'Remove $email?';
  }

  @override
  String get removeMemberMessage =>
      'They will no longer be able to open this shop. Their past records stay.';

  @override
  String get actionCopy => 'Copy';

  @override
  String get copiedLabel => 'Copied';

  @override
  String get joinShopTitle => 'Join a shop';

  @override
  String get joinShopHint =>
      'Have an invite code from the shop owner? Enter it here.';

  @override
  String get inviteCodeLabel => 'Invite code';

  @override
  String get actionJoin => 'Join';

  @override
  String get orCreateShop => 'Or create your own shop:';

  @override
  String get errorInvalidInvite =>
      'That code is wrong, already used or expired.';

  @override
  String get waitingOwnerTitle => 'Waiting for the owner';

  @override
  String get waitingOwnerMessage =>
      'The owner hasn\'t finished setting up this shop yet. Try again later.';

  @override
  String get auditTitle => 'Audit log';

  @override
  String get auditSubtitle =>
      'Who cancelled, refunded, changed prices or adjusted stock';

  @override
  String get auditEmpty => 'Nothing recorded yet.';

  @override
  String auditAction(String action) {
    String _temp0 = intl.Intl.selectLogic(
      action,
      {
        'sale_voided': 'Sale cancelled',
        'sale_refunded': 'Sale refunded',
        'expense_voided': 'Expense cancelled',
        'expense_paid': 'Bill paid',
        'price_changed': 'Price changed',
        'product_added': 'Product added',
        'product_deactivated': 'Product switched off',
        'stock_waste': 'Stock wasted',
        'stock_count': 'Stock counted',
        'stock_opening': 'Starting stock set',
        'entry_reversed': 'Journal entry reversed',
        'year_closed': 'Year closed',
        'member_joined': 'Joined the shop',
        'role_changed': 'Role changed',
        'member_removed': 'Removed from the shop',
        'account_added': 'Account added',
        'account_changed': 'Account changed',
        'account_deleted': 'Account deleted',
        'payment_method_changed': 'Payment method changed',
        'other': 'Change',
      },
    );
    return '$_temp0';
  }

  @override
  String auditBy(String email) {
    return 'by $email';
  }

  @override
  String get guidedTitle => 'Guided entries';

  @override
  String get guidedSubtitle =>
      'Common transactions with the debit and credit filled in';

  @override
  String guidedName(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'Buy equipment',
        'takeLoan': 'Take a loan',
        'repayLoan': 'Repay a loan',
        'depreciation': 'Record depreciation',
        'prepay': 'Pay in advance',
        'usePrepaid': 'Use up an advance payment',
        'other': 'Entry',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedHint(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment':
            'A griddle, fridge, furniture or vehicle the shop will use for years.',
        'takeLoan': 'Money borrowed from a bank or someone else.',
        'repayLoan': 'Part of a loan paid back, with any interest.',
        'depreciation':
            'Wear and tear on equipment for the period (an adjusting entry).',
        'prepay': 'Rent or insurance paid before the months it covers.',
        'usePrepaid':
            'The part of an advance payment used up this period (an adjusting entry).',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedDebitLabel(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'What did you buy?',
        'takeLoan': 'Money went into',
        'repayLoan': 'Which loan?',
        'depreciation': 'Expense account',
        'prepay': 'Paid in advance for',
        'usePrepaid': 'Used up as',
        'other': 'Debit',
      },
    );
    return '$_temp0';
  }

  @override
  String guidedCreditLabel(String t) {
    String _temp0 = intl.Intl.selectLogic(
      t,
      {
        'buyEquipment': 'Paid from',
        'takeLoan': 'Which loan?',
        'repayLoan': 'Paid from',
        'depreciation': 'Wear and tear on',
        'prepay': 'Paid from',
        'usePrepaid': 'Taken from',
        'other': 'Credit',
      },
    );
    return '$_temp0';
  }

  @override
  String get interestLabel => 'Interest paid';

  @override
  String get guidedNoAccounts =>
      'No suitable account yet. Add one in Chart of Accounts first.';

  @override
  String get accountPendingTitle => 'Waiting for approval';

  @override
  String get accountPendingMessage =>
      'Your account is ready. An admin needs to approve it before you can use the app. Tap Refresh once they have.';

  @override
  String get accountDisabledTitle => 'Account disabled';

  @override
  String get accountDisabledMessage =>
      'An admin has disabled your account. Contact them if you think this is a mistake.';

  @override
  String accountDisabledReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get accountLoadFailed =>
      'Couldn\'t check your account. Check your connection and try again.';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get usersTitle => 'Users';

  @override
  String get usersSubtitle => 'Approve sign-ups and choose who can use the app';

  @override
  String get userStatusPending => 'Pending';

  @override
  String get userStatusActive => 'Active';

  @override
  String get userStatusDisabled => 'Disabled';

  @override
  String get usersSearchHint => 'Search by email or name';

  @override
  String get usersEmpty => 'No users here.';

  @override
  String get userNoShop => 'No shop yet';

  @override
  String userSignedUp(String date) {
    return 'Signed up $date';
  }

  @override
  String get adminBadge => 'Admin';

  @override
  String get actionApprove => 'Approve';

  @override
  String get actionDisableUser => 'Disable';

  @override
  String get actionEnableUser => 'Enable again';

  @override
  String get actionMakeAdmin => 'Make admin';

  @override
  String get actionRemoveAdmin => 'Remove admin';

  @override
  String approveUserTitle(String email) {
    return 'Approve $email?';
  }

  @override
  String get approveUserMessage =>
      'They can sign in and create or join a shop.';

  @override
  String disableUserTitle(String email) {
    return 'Disable $email?';
  }

  @override
  String get disableUserMessage =>
      'They can still sign in, but won\'t see any shop data until you enable the account again.';

  @override
  String get disableReasonLabel => 'Reason (shown to them)';

  @override
  String enableUserTitle(String email) {
    return 'Enable $email again?';
  }

  @override
  String makeAdminTitle(String email) {
    return 'Make $email an admin?';
  }

  @override
  String get makeAdminMessage =>
      'Admins can approve, disable and manage every account.';

  @override
  String removeAdminTitle(String email) {
    return 'Remove admin from $email?';
  }

  @override
  String get errorCannotChangeSelf =>
      'You can\'t change your own account here. Ask another admin.';

  @override
  String get errorAccountNotActive => 'This account isn\'t approved yet.';

  @override
  String get adminHomeTitle => 'What would you like to do?';

  @override
  String get adminApproveUsers => 'Approve users';

  @override
  String get adminApproveUsersHint => 'Approve or reject new sign-ups';

  @override
  String get adminEnterDashboard => 'Enter dashboard';

  @override
  String get adminEnterDashboardHint => 'Use the accounting app as normal';

  @override
  String adminPendingCount(String count) {
    return '$count waiting';
  }

  @override
  String get adminMenuTitle => 'Admin menu';

  @override
  String get adminMenuSubtitle => 'Go back to approving users or the dashboard';
}
