// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SmartPesa';

  @override
  String get navHome => 'Home';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get navBudgets => 'Budgets';

  @override
  String get navMore => 'More';

  @override
  String get save => 'Save';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get update => 'Update';

  @override
  String get retry => 'Retry';

  @override
  String get ok => 'OK';

  @override
  String get close => 'Close';

  @override
  String get continueLabel => 'Continue';

  @override
  String get apply => 'Apply';

  @override
  String get filters => 'Filters';

  @override
  String get clearAll => 'Clear all';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get search => 'Search';

  @override
  String get view => 'View';

  @override
  String get record => 'Record';

  @override
  String get parse => 'Parse';

  @override
  String get skip => 'Skip';

  @override
  String get change => 'Change';

  @override
  String get history => 'History';

  @override
  String get addMoney => 'Add money';

  @override
  String get useThis => 'Use this';

  @override
  String get all => 'All';

  @override
  String get allTime => 'All time';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get thisWeek => 'This week';

  @override
  String get thisWeekTitle => 'This Week';

  @override
  String get thisMonth => 'This month';

  @override
  String get lastMonth => 'Last month';

  @override
  String get thisYear => 'This year';

  @override
  String get custom => 'Custom';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get total => 'Total';

  @override
  String get otherLabel => 'Other';

  @override
  String get uncategorized => 'Uncategorized';

  @override
  String get active => 'Active';

  @override
  String get archived => 'Archived';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get settled => 'Settled';

  @override
  String get defaultLabel => 'Default';

  @override
  String get setAsDefault => 'Set as Default';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String errorLabel(String error) {
    return 'Error: $error';
  }

  @override
  String get errorRequired => 'Required';

  @override
  String get errorInvalidNumber => 'Enter a valid number';

  @override
  String get errorPositiveAmount => 'Enter a positive amount';

  @override
  String get errorValidPositiveAmount => 'Enter a valid positive amount';

  @override
  String get errorValidAmount => 'Enter a valid amount';

  @override
  String get errorValidNumberShort => 'Enter a valid balance';

  @override
  String get name => 'Name';

  @override
  String get nameRequired => 'Name *';

  @override
  String get type => 'Type';

  @override
  String get category => 'Category';

  @override
  String get account => 'Account';

  @override
  String get date => 'Date';

  @override
  String get dateAndTime => 'Date & Time';

  @override
  String get time => 'Time';

  @override
  String get header => 'Header';

  @override
  String get description => 'Description';

  @override
  String get amount => 'Amount';

  @override
  String get amountKES => 'Amount (KES)';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get expense => 'Expense';

  @override
  String get income => 'Income';

  @override
  String get transfer => 'Transfer';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageSwahili => 'Kiswahili';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAboutSubtitle => 'M-Pesa budget tracker';

  @override
  String get settingsThemeSystem => 'System default';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemePureDark => 'Pure Dark (OLED)';

  @override
  String get settingsOledSubtitle => 'True black background in dark mode';

  @override
  String get settingsDynamicColor => 'Dynamic color';

  @override
  String get settingsDynamicColorDesc => 'Use wallpaper colors (Android 12+)';

  @override
  String get settingsBiometric => 'Biometric lock';

  @override
  String get settingsBiometricDesc => 'Fingerprint or face to open app';

  @override
  String get settingsBiometricUnavailable =>
      'Screen lock or biometrics not available on this device';

  @override
  String get settingsBiometricRequired =>
      'Authentication required to enable lock';

  @override
  String get settingsAutoLock => 'Auto-lock after';

  @override
  String get settingsAutoLockImmediate => 'Immediately';

  @override
  String get settingsAutoLock1min => 'After 1 minute';

  @override
  String get settingsAutoLock5min => 'After 5 minutes';

  @override
  String get biometricPrompt => 'Authenticate to open SmartPesa';

  @override
  String get biometricLockedTitle => 'App Locked';

  @override
  String get biometricUnlock => 'Unlock';

  @override
  String get overallBudget => 'Overall Budget';

  @override
  String budgetProgressSummary(String spent, String total, String percent) {
    return 'KES $spent / KES $total ($percent%)';
  }

  @override
  String get recentTransactions => 'Recent Transactions';

  @override
  String get seeAll => 'See all';

  @override
  String get couldNotLoadTransactions => 'Could not load your transactions.';

  @override
  String get noTransactionsYet => 'No transactions yet';

  @override
  String get pasteOrAddHint => 'Paste an M-Pesa SMS or add manually';

  @override
  String billsOverdueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills overdue!',
      one: '1 bill overdue!',
    );
    return '$_temp0';
  }

  @override
  String billsDueSoonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills due soon',
      one: '1 bill due soon',
    );
    return '$_temp0';
  }

  @override
  String get spentThisMonth => 'spent this month';

  @override
  String get netWorth => 'Net worth';

  @override
  String get expensesLabel => 'Expenses';

  @override
  String get spendingBreakdown => 'Spending Breakdown';

  @override
  String get subcategory => 'Subcategory';

  @override
  String get noExpensesInPeriod => 'No expenses in this period';

  @override
  String spendingBreakdownSemantic(String details) {
    return 'Spending breakdown: $details';
  }

  @override
  String get pasteMpesaSmsTooltip => 'Paste M-Pesa / Airtel SMS';

  @override
  String get addManuallyTooltip => 'Add Manually';

  @override
  String get clipboardEmpty => 'Clipboard is empty. Copy an M-Pesa SMS first.';

  @override
  String get somethingWentWrong => 'Something went wrong. Please try again.';

  @override
  String get fulizaAlreadyRecorded =>
      'Already recorded — this Fuliza was saved before.';

  @override
  String get fulizaLinkedToast =>
      'Fuliza linked. Transaction updated with Fuliza details.';

  @override
  String get fulizaRecordedToast =>
      'Fuliza recorded. Paste the paired M-Pesa send message next.';

  @override
  String get fulizaRepayAlreadyRecorded =>
      'Already recorded — this Fuliza repayment was saved before.';

  @override
  String fulizaRepaidToast(String amount) {
    return 'Fuliza repaid: $amount · Recorded';
  }

  @override
  String alreadyRecordedWithDate(String ref, String date) {
    return 'Already recorded — $ref was saved on $date.';
  }

  @override
  String get pasteMpesaSmsTitle => 'Paste M-Pesa / Airtel SMS';

  @override
  String get pasteMpesaHint =>
      'Paste your M-Pesa or Airtel Money message here...';

  @override
  String get pasteMpesaFirstError =>
      'Paste an M-Pesa or Airtel Money message first.';

  @override
  String couldNotParseError(String error) {
    return 'Could not parse: $error';
  }

  @override
  String get deleteTransactionTooltip => 'Delete transaction';

  @override
  String feeBadge(String fee) {
    return '+$fee fee';
  }

  @override
  String get fulizaBadge => 'Fuliza';

  @override
  String transactionSemantics(String kind, String amount, String header,
      String categoryPart, String date) {
    return '$kind of $amount, $header$categoryPart, $date';
  }

  @override
  String get transactionsTitle => 'Transactions';

  @override
  String get searchTransactionsHint => 'Search transactions...';

  @override
  String get closeSearch => 'Close search';

  @override
  String get filterByAccount => 'Filter by Account';

  @override
  String get noTransactionsFound => 'No transactions found';

  @override
  String get deleteTransactionTitle => 'Delete Transaction';

  @override
  String deleteItemQuestion(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String deletedItemToast(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String transactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String get pickCategory => 'Pick category';

  @override
  String get pickAccount => 'Pick account';

  @override
  String get addTransaction => 'Add Transaction';

  @override
  String get editTransaction => 'Edit Transaction';

  @override
  String get completeTransaction => 'Complete Transaction';

  @override
  String get updateTransaction => 'Update Transaction';

  @override
  String get saveTransaction => 'Save Transaction';

  @override
  String get titleRequired => 'Title *';

  @override
  String get titleHint => 'e.g. Groceries at Naivas';

  @override
  String get titleValidation => 'Give this transaction a title';

  @override
  String get paidTo => 'Paid to';

  @override
  String get receivedFrom => 'Received from';

  @override
  String get note => 'Note';

  @override
  String get paidToHint => 'Person, shop or paybill';

  @override
  String get receivedFromHint => 'Sender or source';

  @override
  String get noteHint => 'Optional note';

  @override
  String get chooseCategory => 'Choose a category';

  @override
  String get suggestedFromPast => 'Suggested from past entries';

  @override
  String get tapToSelect => 'Tap to select';

  @override
  String get addTransactionFee => 'Add transaction fee';

  @override
  String get transactionFeeKes => 'Transaction fee (KES)';

  @override
  String get mpesaOrBankCharge => 'M-Pesa or bank charge';

  @override
  String amountPlusFee(String total) {
    return 'Amount + fee: $total';
  }

  @override
  String get accountWalletRequired => 'Account / Wallet *';

  @override
  String get accountWallet => 'Account / Wallet';

  @override
  String get selectAccount => 'Select account';

  @override
  String get fromAccount => 'From Account';

  @override
  String get fromAccountRequired => 'From Account *';

  @override
  String get selectSourceAccount => 'Select source account';

  @override
  String get toAccount => 'To Account';

  @override
  String get toAccountRequired => 'To Account *';

  @override
  String get selectDestAccount => 'Select destination account';

  @override
  String get selectDifferentDestAccount =>
      'Select a destination account different from the source';

  @override
  String get accountsMustDiffer => 'Accounts must be different';

  @override
  String get couldNotLoadAccounts => 'Could not load accounts';

  @override
  String get noAccountsAvailable => 'No accounts available';

  @override
  String get moreOptions => 'More options';

  @override
  String get excludeFromBudget => 'Exclude from budget';

  @override
  String get excludeFromBudgetDesc => 'Does not count against spending limits';

  @override
  String get autoFilledMpesa => 'Auto-filled from M-Pesa';

  @override
  String autoFilledMpesaRef(String ref) {
    return 'Auto-filled from M-Pesa · $ref';
  }

  @override
  String get autoFilledAirtel => 'Auto-filled from Airtel Money';

  @override
  String autoFilledAirtelRef(String ref) {
    return 'Auto-filled from Airtel Money · $ref';
  }

  @override
  String fulizaUsedBanner(String amount, String fee) {
    return 'Fuliza used: $amount (fee: $fee)';
  }

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesBody =>
      'You have unsaved changes on this transaction.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discard => 'Discard';

  @override
  String get amountRequired => 'Amount is required';

  @override
  String get amountGreaterThanZero => 'Amount must be greater than 0';

  @override
  String get enterValidCost => 'Enter a valid cost';

  @override
  String get transactionUpdated => 'Transaction updated';

  @override
  String get transactionSaved => 'Transaction saved!';

  @override
  String get alreadySavedMpesa =>
      'Already saved — this mobile money transaction was recorded before.';

  @override
  String get couldNotUpdateTransaction =>
      'Could not update the transaction. Try again.';

  @override
  String get couldNotSaveTransaction =>
      'Could not save the transaction. Try again.';

  @override
  String get addBorrowerInDesc => 'Add who you lent to in Description';

  @override
  String get addLenderInDesc => 'Add lender name in Description / Payee';

  @override
  String get selectWhoRepaying => 'Select who is repaying';

  @override
  String get borrowerNoOutstanding =>
      'Selected borrower no longer has an outstanding balance. Please re-select.';

  @override
  String amountExceedsOutstanding(String amount) {
    return 'Amount exceeds outstanding balance of $amount';
  }

  @override
  String get borrower => 'Borrower';

  @override
  String get borrowerRequired => 'Borrower *';

  @override
  String get noOutstandingLoans => 'No outstanding loans to repay';

  @override
  String get couldNotLoadBorrowers => 'Could not load borrowers';

  @override
  String get lender => 'Lender';

  @override
  String get lenderRepaidRequired => 'Lender being repaid *';

  @override
  String get selectLoanToRepay => 'Select loan to repay';

  @override
  String get noOpenBorrowedLoans => 'No open borrowed loans to link';

  @override
  String get couldNotLoadLenders => 'Could not load lenders';

  @override
  String get actualCreditedOptional => 'Actual amount credited (optional)';

  @override
  String get actualCreditedHint => 'e.g. 570 if 600 was borrowed';

  @override
  String get actualCreditedHelper =>
      'Deductions (shortfall) will be tracked under Bridge charges';

  @override
  String get cannotExceedBorrowed => 'Cannot exceed borrowed amount';

  @override
  String get evaluateExpressionTooltip => 'Evaluate expression';

  @override
  String get enterValidExpression => 'Enter a valid expression';

  @override
  String get evaluateExpressionFirst => 'Evaluate the expression first';

  @override
  String get budgetsTitle => 'Budgets';

  @override
  String get showActive => 'Show active';

  @override
  String get showArchived => 'Show archived';

  @override
  String get noArchivedBudgets => 'No archived budgets';

  @override
  String get noBudgetsSetYet => 'No budgets set yet';

  @override
  String get createBudget => 'Create Budget';

  @override
  String get editBudget => 'Edit Budget';

  @override
  String get deleteBudgetTitle => 'Delete Budget';

  @override
  String deleteBudgetConfirm(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String get budgetCreated => 'Budget created';

  @override
  String get budgetUpdated => 'Budget updated';

  @override
  String get budgetDeleted => 'Budget deleted';

  @override
  String get budgetArchived => 'Budget archived';

  @override
  String get budgetUnarchived => 'Budget unarchived';

  @override
  String get archiveBudgetTooltip => 'Archive budget';

  @override
  String get unarchiveBudgetTooltip => 'Unarchive budget';

  @override
  String get editBudgetTooltip => 'Edit budget';

  @override
  String get deleteBudgetTooltip => 'Delete budget';

  @override
  String get monthly => 'Monthly';

  @override
  String get weekly => 'Weekly';

  @override
  String get daily => 'Daily';

  @override
  String get yearly => 'Yearly';

  @override
  String get period => 'Period';

  @override
  String startWithDate(String date) {
    return 'Start: $date';
  }

  @override
  String endWithDate(String date) {
    return 'End: $date';
  }

  @override
  String get overallBudgetAllExpenses => 'Overall Budget (All Expenses)';

  @override
  String get useOverallBudget => 'Use Overall Budget';

  @override
  String get rolloverRemainingBudget => 'Rollover remaining budget';

  @override
  String get rolloverSubtitle => 'Carry over unused amount to next period';

  @override
  String rolloverPlusBadge(String amount) {
    return '+$amount rollover';
  }

  @override
  String rolloverIncludes(String amount) {
    return 'Includes $amount rollover from previous period';
  }

  @override
  String overBudgetBy(String amount) {
    return 'Over budget by $amount';
  }

  @override
  String amountLeft(String amount) {
    return '$amount left';
  }

  @override
  String amountRemaining(String amount) {
    return '$amount remaining';
  }

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get noRemainingBudget => 'No remaining budget';

  @override
  String get periodEnded => 'Period ended';

  @override
  String recommendedDaily(String daily, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$daily / day for the remaining $_temp0';
  }

  @override
  String get contributingTransactions => 'Contributing Transactions';

  @override
  String get noExpensesInPeriodYet => 'No expenses in this period yet';

  @override
  String get budgetAmountRequired => 'Amount (KES) *';

  @override
  String get budgetNameRequiredError => 'Name is required';

  @override
  String get accountsTitle => 'Accounts & Wallets';

  @override
  String get totalBalance => 'Total Balance';

  @override
  String get noAccountsYet => 'No accounts yet. Tap + to add one.';

  @override
  String get errorLoadingAccounts => 'Error loading accounts';

  @override
  String get addAccount => 'Add Account';

  @override
  String get editAccount => 'Edit Account';

  @override
  String get enterAccountName => 'Enter account name';

  @override
  String get openingBalance => 'Opening Balance';

  @override
  String get colorLabel => 'Color';

  @override
  String get transferBetweenAccounts => 'Transfer Between Accounts';

  @override
  String get feeKes => 'Fee (KES)';

  @override
  String get feeCannotBeNegative => 'Fee cannot be negative';

  @override
  String get needTwoAccountsToTransfer =>
      'Need at least 2 active accounts to transfer';

  @override
  String get transferRecorded => 'Transfer recorded';

  @override
  String get deleteAccountTitle => 'Delete Account';

  @override
  String deleteAccountConfirm(String name) {
    return 'Delete \"$name\"? All linked transactions will lose their account reference.';
  }

  @override
  String accountSetAsDefault(String name) {
    return '$name set as default';
  }

  @override
  String accountArchived(String name) {
    return '$name archived';
  }

  @override
  String accountUnarchived(String name) {
    return '$name unarchived';
  }

  @override
  String get balanceLabel => 'Balance';

  @override
  String get adjustBalance => 'Adjust Balance';

  @override
  String get newBalance => 'New Balance';

  @override
  String totalCount(int count) {
    return '$count total';
  }

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get noCategories => 'No categories';

  @override
  String get noArchivedCategories => 'No archived categories';

  @override
  String get addSubcategory => 'Add subcategory';

  @override
  String get newCategory => 'New Category';

  @override
  String get editCategory => 'Edit Category';

  @override
  String get parentCategory => 'Parent Category';

  @override
  String get noneTopLevel => 'None (Top-level)';

  @override
  String get iconLabel => 'Icon';

  @override
  String get selectCategory => 'Select Category';

  @override
  String noTypeCategoriesFound(String type) {
    return 'No $type categories found';
  }

  @override
  String get debtsTitle => 'Loans & Debts';

  @override
  String get lendMoney => 'Lend money';

  @override
  String get addDebt => 'Add debt';

  @override
  String get theyOweMe => 'They owe me';

  @override
  String get iOweThem => 'I owe them';

  @override
  String get noLoansGiven => 'No loans given';

  @override
  String get noLoansGivenDesc => 'Track money you have lent to others.';

  @override
  String get noDebtsOwed => 'No debts owed';

  @override
  String get noDebtsOwedDesc => 'Track money you have borrowed from others.';

  @override
  String unableToLoadDebts(String error) {
    return 'Unable to load debts: $error';
  }

  @override
  String get noRepaymentsYet => 'No repayments yet';

  @override
  String repaymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count repayments',
      one: '1 repayment',
    );
    return '$_temp0';
  }

  @override
  String get overdue => 'Overdue';

  @override
  String get outstanding => 'Outstanding';

  @override
  String dueDateLabel(String date) {
    return 'Due $date';
  }

  @override
  String dueColonDate(String date) {
    return 'Due: $date';
  }

  @override
  String get repay => 'Repay';

  @override
  String get recordPayment => 'Record payment';

  @override
  String get recordRepayment => 'Record repayment';

  @override
  String get editDebt => 'Edit debt';

  @override
  String get addLoanGiven => 'Add loan given';

  @override
  String get personBorrower => 'Person (borrower)';

  @override
  String get personOrLender => 'Person or lender';

  @override
  String get enterAName => 'Please enter a name';

  @override
  String get direction => 'Direction';

  @override
  String get iBorrowed => 'I borrowed';

  @override
  String get iLent => 'I lent';

  @override
  String get personal => 'Personal';

  @override
  String get mshwari => 'M-Shwari';

  @override
  String get hustlerFund => 'Hustler Fund';

  @override
  String get bridge => 'Bridge';

  @override
  String get principalKes => 'Principal (KES)';

  @override
  String get enterPositivePrincipal => 'Enter a positive principal';

  @override
  String get actualCreditedKes => 'Actual amount credited (KES)';

  @override
  String get actualCreditedBridgeExample =>
      'e.g. borrow 600 but only 570 hits your M-Pesa';

  @override
  String get totalInterestExtraKes => 'Total interest/repayment extra (KES)';

  @override
  String get enterZeroOrMore => 'Enter 0 or more';

  @override
  String get noAccountTrackOnly => 'No account (track only)';

  @override
  String get addDueDate => 'Add due date';

  @override
  String get clearDueDate => 'Clear due date';

  @override
  String unableToSaveDebt(String error) {
    return 'Unable to save debt: $error';
  }

  @override
  String repayTarget(String name) {
    return 'Repay $name';
  }

  @override
  String amountMaxOutstanding(String amount) {
    return 'Amount, max $amount';
  }

  @override
  String get amountUpToOutstanding =>
      'Enter an amount up to the outstanding balance';

  @override
  String get payFromAccount => 'Pay from account';

  @override
  String get receiveIntoAccount => 'Receive into account';

  @override
  String get alsoDeleteLinkedTxns => 'Also delete linked ledger transactions';

  @override
  String get alsoDeleteLinkedTxn => 'Also delete linked ledger transaction';

  @override
  String get loanReceivedLabel => 'Loan received';

  @override
  String get loanDisbursedLabel => 'Loan disbursed';

  @override
  String get repaymentLabel => 'Repayment';

  @override
  String get editDebtTooltip => 'Edit debt';

  @override
  String get deleteDebtTooltip => 'Delete debt';

  @override
  String get totalBorrowed => 'Total borrowed';

  @override
  String get totalLent => 'Total lent';

  @override
  String get repaid => 'Repaid';

  @override
  String interestFeesLabel(String amount) {
    return 'Interest/Fees: $amount';
  }

  @override
  String get timeline => 'Timeline';

  @override
  String get noTransactionHistory => 'No transaction history';

  @override
  String get debtUpdated => 'Debt updated';

  @override
  String get deleteDebtTitle => 'Delete debt';

  @override
  String deleteDebtConfirm(String name) {
    return 'Delete \"$name\" and all its repayment records?';
  }

  @override
  String get deleteRepaymentTitle => 'Delete repayment';

  @override
  String deleteRepaymentConfirm(String amount) {
    return 'Remove repayment of $amount and restore outstanding balance?';
  }

  @override
  String get repaymentDeleted => 'Repayment deleted';

  @override
  String get deleteRepaymentTooltip => 'Delete repayment';

  @override
  String get excessBadge => 'Excess';

  @override
  String get excessSectionHeader => 'Excess';

  @override
  String get excessCredit => 'Excess (Overpaid)';

  @override
  String get excessReducesNextLoan => 'Automatically reduces their next loan';

  @override
  String get amountKes => 'Amount (KES)';

  @override
  String get newOrUnrecordedBorrower =>
      'New / unrecorded loan (use \'Received from\')';

  @override
  String unrecordedLoanAccountHint(String name) {
    return 'Unrecorded loan — will credit $name as excess';
  }

  @override
  String get unrecordedLoanExcessHelper =>
      'Recorded as excess credit under the \'Received from\' name';

  @override
  String get selectBorrowerOrEnterName =>
      'Select a borrower or enter their name in \'Received from\'';

  @override
  String get borrowerNotFound =>
      'Selected borrower could not be found. Please re-select.';

  @override
  String overpaymentExcessHelper(String amount) {
    return 'Will leave an excess of $amount (reduces their next loan)';
  }

  @override
  String get settledExcessHelper =>
      'Settled — payment will be recorded as excess';

  @override
  String currentExcessHelper(String amount) {
    return 'Current excess: $amount — payment adds to excess';
  }

  @override
  String get recordLoanRepaymentTitle => 'Record loan repayment';

  @override
  String get recordLoanRepaymentDesc =>
      'If no loan was recorded yet or the payment exceeds the balance, the extra is saved as an excess credit.';

  @override
  String get bridgeChargesTitle => 'Bridge Loan Charges';

  @override
  String get totalBridgeCharges => 'Total Bridge charges';

  @override
  String get upfrontDeductionsShortfall => 'Upfront deductions (shortfall)';

  @override
  String get upfrontDeductionsTooltip =>
      'Difference between borrowed principal and credited cash';

  @override
  String get repaymentInterest => 'Repayment interest';

  @override
  String get repaymentInterestTooltip => 'Extra paid back on top of principal';

  @override
  String get totalPrincipalBorrowed => 'Total principal borrowed';

  @override
  String get totalLoans => 'Total loans';

  @override
  String get loansHeader => 'Loans';

  @override
  String borrowedAmount(String amount) {
    return 'Borrowed $amount';
  }

  @override
  String upfrontDeductionRow(String shortfall, String received) {
    return 'Upfront deduction: $shortfall (received $received)';
  }

  @override
  String repaymentInterestRow(String amount) {
    return 'Repayment interest: $amount';
  }

  @override
  String outstandingRow(String amount) {
    return 'Outstanding: $amount';
  }

  @override
  String settledOnDate(String date) {
    return 'Settled: $date';
  }

  @override
  String lastPaymentOnDate(String date) {
    return 'Last payment: $date';
  }

  @override
  String get totalChargesLabel => 'total charges';

  @override
  String get noBridgeLoansInPeriod => 'No Bridge loans found in this period';

  @override
  String get noBridgeLoansRecorded => 'No Bridge loans recorded yet';

  @override
  String get bridgeEmptyHint =>
      'Record a loan received from Bridge under Income with category \"Loan Received\"';

  @override
  String get fulizaTitle => 'Fuliza M-PESA';

  @override
  String get fulizaUsageHistory => 'Fuliza Usage History';

  @override
  String get fulizaBalanceCleared => 'Fuliza balance cleared.';

  @override
  String fulizaRepaymentRecorded(String amount) {
    return 'Fuliza repayment of $amount recorded.';
  }

  @override
  String get recordFulizaRepayment => 'Record Fuliza Repayment';

  @override
  String outstandingHelper(String amount) {
    return 'Outstanding: $amount';
  }

  @override
  String get fulizaOutstanding => 'Fuliza Outstanding';

  @override
  String get noFulizaBalance => 'No Fuliza Balance';

  @override
  String dueDateOverdue(String date) {
    return 'Due $date — OVERDUE';
  }

  @override
  String get recordRepaymentButton => 'Record Repayment';

  @override
  String totalFeesPaid(String amount) {
    return 'Total fees paid: $amount';
  }

  @override
  String repaidAmount(String amount) {
    return 'Repaid $amount';
  }

  @override
  String refPrefix(String ref) {
    return 'Ref: $ref';
  }

  @override
  String accessFeeRow(String amount) {
    return 'Access fee: $amount';
  }

  @override
  String get noFulizaUsageRecorded => 'No Fuliza usage recorded';

  @override
  String get pasteFulizaHint =>
      'Paste Fuliza M-PESA SMS messages to track your Fuliza usage';

  @override
  String get goalsTitle => 'Savings goals';

  @override
  String get addGoal => 'Add goal';

  @override
  String unableToLoadGoals(String error) {
    return 'Unable to load goals: $error';
  }

  @override
  String get savingsGoalSaved => 'Savings goal saved';

  @override
  String get editSavingsGoal => 'Edit savings goal';

  @override
  String get addSavingsGoal => 'Add savings goal';

  @override
  String get goalName => 'Goal name';

  @override
  String get enterGoalName => 'Enter a goal name';

  @override
  String get targetKes => 'Target (KES)';

  @override
  String get enterPositiveTarget => 'Enter a positive target amount';

  @override
  String get addTargetDate => 'Add target date';

  @override
  String targetDateLabel(String date) {
    return 'Target $date';
  }

  @override
  String get clearTargetDate => 'Clear target date';

  @override
  String unableToSaveGoal(String error) {
    return 'Unable to save goal: $error';
  }

  @override
  String addToGoal(String name) {
    return 'Add to $name';
  }

  @override
  String get fromAccountLower => 'From account';

  @override
  String unableToRecordContribution(String error) {
    return 'Unable to record contribution: $error';
  }

  @override
  String get contributionHistory => 'Contribution history';

  @override
  String goalAmountProgress(String current, String target) {
    return '$current of $target';
  }

  @override
  String remainingTarget(String amount, String targetPart) {
    return 'Remaining $amount$targetPart';
  }

  @override
  String addedContributionTo(String name) {
    return 'Added contribution to $name';
  }

  @override
  String get goalUpdated => 'Goal updated';

  @override
  String get deleteGoalTitle => 'Delete goal';

  @override
  String deleteGoalConfirm(String name) {
    return 'Delete \"$name\" and its contribution history?';
  }

  @override
  String goalContributionsHeader(String name) {
    return '$name · Contributions';
  }

  @override
  String unableToLoadContributions(String error) {
    return 'Unable to load contributions: $error';
  }

  @override
  String get noContributionsYet => 'No contributions recorded yet.';

  @override
  String get deleteContributionTitle => 'Delete contribution';

  @override
  String get deleteContributionConfirm =>
      'Remove this contribution from the goal total?';

  @override
  String get deleteContributionTooltip => 'Delete contribution';

  @override
  String get noSavingsGoals => 'No savings goals';

  @override
  String get noSavingsGoalsDesc =>
      'Set a target, then allocate money from an account.';

  @override
  String get recurringTitle => 'Recurring & Bills';

  @override
  String get addRecurringTooltip => 'Add Recurring Bill';

  @override
  String get monthlyCommitments => 'Monthly Commitments';

  @override
  String overdueCountBadge(int count) {
    return '$count Overdue';
  }

  @override
  String activeCountBadge(int count) {
    return '$count Active';
  }

  @override
  String get upcomingAndDue => 'Upcoming & Due';

  @override
  String get allSubscriptions => 'All Subscriptions';

  @override
  String get noUpcomingBillsDue => 'No upcoming bills due';

  @override
  String get noUpcomingBillsDueDesc =>
      'Bills due or overdue within the next 30 days appear here.';

  @override
  String get noRecurringTransactions => 'No recurring transactions';

  @override
  String get noRecurringTransactionsDesc =>
      'Set up recurring bills, salaries, rent, and subscriptions.';

  @override
  String recordedPaymentToast(String name) {
    return 'Recorded \"$name\" payment';
  }

  @override
  String get skipOccurrenceTitle => 'Skip this occurrence?';

  @override
  String skipOccurrenceBody(String name) {
    return 'Skip payment for \"$name\"? Next due date will advance to the following cycle without creating a ledger transaction.';
  }

  @override
  String skippedOccurrenceToast(String name) {
    return 'Skipped \"$name\" occurrence';
  }

  @override
  String get deleteRecurringTitle => 'Delete Recurring Item?';

  @override
  String deleteRecurringBody(String name) {
    return 'Delete \"$name\"? Past recorded transactions will remain in your ledger.';
  }

  @override
  String recordPaidTitle(String name) {
    return 'Record \"$name\" as Paid?';
  }

  @override
  String get recordPaidBody =>
      'This will log a transaction in your ledger and advance the due date to the next cycle.';

  @override
  String get amountPaidKes => 'Amount Paid (KES)';

  @override
  String get paymentDate => 'Payment Date';

  @override
  String get confirmPaid => 'Confirm Paid';

  @override
  String overdueByDays(int days) {
    return 'Overdue by ${days}d';
  }

  @override
  String get dueToday => 'Due Today';

  @override
  String get dueTomorrow => 'Due Tomorrow';

  @override
  String dueInDays(int days) {
    return 'Due in ${days}d';
  }

  @override
  String get markAsPaid => 'Mark as Paid';

  @override
  String get editRecurring => 'Edit Recurring';

  @override
  String get newRecurringAndBill => 'New Recurring & Bill';

  @override
  String get payeeSubscriptionRequired => 'Payee / Subscription Name *';

  @override
  String get payeeSubscriptionHint =>
      'e.g., Netflix, Home Internet, Rent, Salary';

  @override
  String get pleaseEnterName => 'Please enter a name';

  @override
  String get pleaseEnterAmount => 'Please enter amount';

  @override
  String get frequency => 'Frequency';

  @override
  String get interval => 'Interval';

  @override
  String get mustBeAtLeastOne => 'Must be >= 1';

  @override
  String get intervalAtLeastOne => 'Interval must be at least 1';

  @override
  String get nextDueDate => 'Next Due Date';

  @override
  String get endDateOptional => 'End Date (Optional)';

  @override
  String get runsIndefinitely => 'Runs indefinitely';

  @override
  String get setEnd => 'Set End';

  @override
  String get defaultAccount => 'Default Account';

  @override
  String categoryWithName(String name) {
    return 'Category: $name';
  }

  @override
  String get autoRecordWhenDue => 'Auto-record when due';

  @override
  String get autoRecordWhenDueDesc =>
      'Automatically log transactions when the app opens on or after the due date';

  @override
  String get notesBillingHint => 'Account number, billing notes, etc.';

  @override
  String repeatsSummary(String freq, String date) {
    return 'Repeats $freq, starting $date.';
  }

  @override
  String get createRecurringItem => 'Create Recurring Item';

  @override
  String get subscriptionUpdated => 'Subscription updated';

  @override
  String get recurringBillSaved => 'Recurring bill saved';

  @override
  String everyNDays(int count) {
    return 'Every $count days';
  }

  @override
  String everyNWeeks(int count) {
    return 'Every $count weeks';
  }

  @override
  String everyNMonths(int count) {
    return 'Every $count months';
  }

  @override
  String everyNYears(int count) {
    return 'Every $count years';
  }

  @override
  String get insightsTitle => 'Insights';

  @override
  String unableToLoadInsights(String error) {
    return 'Unable to load insights: $error';
  }

  @override
  String get cashflowSummary => 'Cashflow summary';

  @override
  String get spent => 'Spent';

  @override
  String get net => 'Net';

  @override
  String avgDailySpend(String amount) {
    return 'Avg daily spend: $amount/day';
  }

  @override
  String upPercentFromPrevious(String percent) {
    return 'Up $percent% from previous period';
  }

  @override
  String downPercentFromPrevious(String percent) {
    return 'Down $percent% from previous period';
  }

  @override
  String get dailyCashflow => 'Daily cashflow';

  @override
  String get weeklyCashflow => 'Weekly cashflow';

  @override
  String get monthlyCashflow => 'Monthly cashflow';

  @override
  String get noCashflowInPeriod => 'No cashflow in this period';

  @override
  String get spendingByCategory => 'Spending by category';

  @override
  String get netWorthTrend => 'Net worth trend';

  @override
  String get moreTitle => 'More';

  @override
  String get searchFeaturesHint => 'Search features...';

  @override
  String get noMatchingFeatures => 'No matching features found';

  @override
  String get sectionMoney => 'Money';

  @override
  String get sectionAutomation => 'Automation';

  @override
  String get sectionOrganize => 'Organize';

  @override
  String get sectionApp => 'App';

  @override
  String get moreAccounts => 'Accounts';

  @override
  String get moreLoansAndDebts => 'Loans & Debts';

  @override
  String get moreBridgeCharges => 'Bridge Charges';

  @override
  String get moreBridgeChargesSub => 'Track costs from Bridge loans';

  @override
  String get moreFulizaOverdraft => 'Fuliza Overdraft';

  @override
  String get moreRecurringBills => 'Recurring & Bills';

  @override
  String get moreCategories => 'Categories';

  @override
  String get moreSavingsGoals => 'Savings Goals';

  @override
  String get moreInsights => 'Insights & Analytics';

  @override
  String get moreSettings => 'Settings';

  @override
  String get moreExportBackup => 'Export & Backup';

  @override
  String get portabilityTitle => 'Export & backup';

  @override
  String get csvHeading => 'CSV';

  @override
  String get csvDescription =>
      'Export tables or import standard transaction CSVs.';

  @override
  String get exportCsvFiles => 'Export CSV files';

  @override
  String get importTransactionsCsv => 'Import transactions CSV';

  @override
  String get encryptedBackupHeading => 'Encrypted backup';

  @override
  String get encryptedBackupDesc =>
      'Backups use authenticated encryption and a passphrase.';

  @override
  String get createEncryptedBackup => 'Create encrypted backup';

  @override
  String get restoreEncryptedBackup => 'Restore encrypted backup';

  @override
  String get exportCsvTitle => 'Export CSV';

  @override
  String get exportAllToFolder => 'Export all to folder';

  @override
  String get exportAllCsvSub =>
      'transactions.csv, accounts.csv, categories.csv';

  @override
  String get transactionsCsv => 'Transactions CSV';

  @override
  String get accountsCsv => 'Accounts CSV';

  @override
  String get categoriesCsv => 'Categories CSV';

  @override
  String get folderPickerUnavailable =>
      'Folder selection is unavailable here. Choose a single CSV file instead.';

  @override
  String get exportingCsvFiles => 'Exporting CSV files...';

  @override
  String get exported3CsvFiles => 'Exported 3 CSV files.';

  @override
  String get couldNotWriteCsvFiles => 'Could not write CSV files.';

  @override
  String get preparingCsvExport => 'Preparing CSV export...';

  @override
  String get csvExportSaved => 'CSV export saved.';

  @override
  String get couldNotExportCsv => 'Could not export CSV.';

  @override
  String couldNotOpenFile(String error) {
    return 'Could not open file: $error';
  }

  @override
  String get importingCsv => 'Importing CSV...';

  @override
  String importedCsvResult(int imported, int skipped) {
    return 'Imported $imported; skipped $skipped duplicates.';
  }

  @override
  String get couldNotImportCsv => 'Could not import CSV file.';

  @override
  String get createBackupTitle => 'Create backup';

  @override
  String get encryptingBackup => 'Encrypting backup...';

  @override
  String get encryptedBackupSaved => 'Encrypted backup saved.';

  @override
  String get couldNotCreateBackup => 'Could not create encrypted backup.';

  @override
  String couldNotOpenBackupFile(String error) {
    return 'Could not open backup file: $error';
  }

  @override
  String get restoreBackupTitle => 'Restore backup';

  @override
  String get decryptingRestoringBackup => 'Decrypting and restoring backup...';

  @override
  String get backupRestored => 'Backup restored.';

  @override
  String get couldNotRestoreBackup =>
      'Could not restore backup. Check the passphrase and file.';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get passphraseRequired => 'Passphrase is required';

  @override
  String get passphraseMinLength => 'Use at least 8 characters';

  @override
  String get confirmPassphrase => 'Confirm passphrase';

  @override
  String get passphrasesDoNotMatch => 'Passphrases do not match';

  @override
  String operationFailed(String error) {
    return 'Operation failed: $error';
  }

  @override
  String get restoreConfirmTitle => 'Replace current data?';

  @override
  String get restoreConfirmBody =>
      'Restoring permanently replaces all current app data.';

  @override
  String get restore => 'Restore';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get categories => 'Categories';

  @override
  String get selectCategories => 'Select Categories';

  @override
  String get searchCategoriesHint => 'Search categories...';

  @override
  String categoriesSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories selected',
      one: '1 category selected',
      zero: 'Overall Budget (All Expenses)',
    );
    return '$_temp0';
  }

  @override
  String allSubcategoriesCount(int count) {
    return 'All $count subcategories';
  }

  @override
  String selectedOfTotalSubcategories(int selected, int total) {
    return '$selected of $total selected';
  }

  @override
  String subcategoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subcategories',
      one: '1 subcategory',
    );
    return '$_temp0';
  }

  @override
  String get clearSelection => 'Clear';

  @override
  String get includedCategories => 'Included Categories';

  @override
  String get chooseProvider => 'Choose Provider';

  @override
  String get kenyanBanks => 'Kenyan Banks';

  @override
  String get mobileMoney => 'Mobile Money';

  @override
  String get cashAndCustom => 'Cash & Custom';

  @override
  String get customAccount => 'Custom Account';

  @override
  String get customAccountSub => 'Create your own wallet or bank';

  @override
  String get searchProvidersHint => 'Search banks or wallets...';

  @override
  String get addYourBank => 'Add Your Bank';

  @override
  String get addYourBankSubtitle =>
      'Pick the Kenyan bank you actually use — Equity, KCB, Co-op, NCBA & more';

  @override
  String get moreBanks => 'More banks';

  @override
  String get changeBrand => 'Change Bank / Brand';

  @override
  String get pasteMpesaSmsAction => 'Paste M-Pesa / Airtel SMS';

  @override
  String get addBankQuick => 'Add Bank';

  @override
  String get addManuallyQuick => 'Add Manually';

  @override
  String get accountProviderLabel => 'Brand / Provider';

  @override
  String get brandPreview => 'Card Preview';

  @override
  String get batchPasteTitle => 'Batch Import M-Pesa & Airtel';

  @override
  String get batchPasteHint =>
      'Paste one or more M-Pesa or Airtel Money SMS messages here...';

  @override
  String get pasteFromClipboard => 'Paste';

  @override
  String get parseMessages => 'Parse Messages';

  @override
  String batchReadyCount(int count) {
    return '$count ready';
  }

  @override
  String batchDuplicateCount(int count) {
    return '$count duplicate';
  }

  @override
  String batchUnparsedCount(int count) {
    return '$count unparsed';
  }

  @override
  String get duplicateBadge => 'Duplicate';

  @override
  String importSelectedCount(int count) {
    return 'Import $count';
  }

  @override
  String batchImportSuccess(int count) {
    return 'Imported $count transactions';
  }

  @override
  String batchImportSuccessWithSkipped(int count, int skipped) {
    return 'Imported $count transactions ($skipped skipped)';
  }

  @override
  String get batchImportNothingNew => 'No new transactions to import';

  @override
  String get batchImportAction => 'Batch Import';

  @override
  String get sharedTextNotMpesa =>
      'Shared text is not a recognized M-Pesa or Airtel Money SMS';

  @override
  String get categoryBreakdownTitle => 'Category Breakdown';

  @override
  String categoryBreakdownShare(int percent) {
    return '$percent% of spent';
  }

  @override
  String categoryTxnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expenses',
      one: '1 expense',
      zero: 'No expenses',
    );
    return '$_temp0';
  }

  @override
  String get pinnedBudgets => 'Pinned Budgets';

  @override
  String get pinToHome => 'Pin to Home';

  @override
  String get unpinFromHome => 'Unpin from Home';

  @override
  String get budgetPinnedToHome => 'Pinned to Home';

  @override
  String get budgetUnpinnedFromHome => 'Unpinned from Home';

  @override
  String maxPinnedBudgetsReached(int max) {
    return 'You can pin up to $max budgets on Home';
  }

  @override
  String budgetWarning80Alert(String name, int percent) {
    return 'Heads up: $name budget reached $percent%';
  }

  @override
  String budgetExceededAlert(String name, int percent) {
    return 'Over budget: $name is now at $percent%';
  }

  @override
  String get remindBeforeDue => 'Remind when due';

  @override
  String get remindBeforeDueDesc =>
      'Send a local reminder when this bill is due or overdue';

  @override
  String debtDueSoonBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count debts/Fuliza due soon',
      one: '1 debt or Fuliza balance due soon',
    );
    return '$_temp0';
  }

  @override
  String debtOverdueBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count debt/Fuliza payments overdue',
      one: '1 debt or Fuliza payment overdue',
    );
    return '$_temp0';
  }

  @override
  String get splitAcrossCategories => 'Split across categories';

  @override
  String get splitAcrossCategoriesDesc =>
      'Divide this payment across multiple categories';

  @override
  String get addSplitRow => 'Add category split';

  @override
  String get splitNoteHint => 'Note (optional)';

  @override
  String splitBalanced(String total) {
    return 'Split balanced ($total)';
  }

  @override
  String splitRemainingAmount(String amount) {
    return '$amount left to assign';
  }

  @override
  String splitOverAllocated(String amount) {
    return 'Over by $amount';
  }

  @override
  String get fillRemaining => 'Fill remaining';

  @override
  String get splitRequiresTwoRows => 'Add at least 2 split categories';

  @override
  String get splitSelectAllCategories =>
      'Select a category for every split row';

  @override
  String get splitAmountsMustMatch =>
      'Split amounts must equal the transaction total';

  @override
  String splitCountBadge(int count) {
    return 'Split ($count)';
  }

  @override
  String get backupReminderTitle => 'Back up your data';

  @override
  String get backupReminderNever =>
      'You haven\'t exported an encrypted backup yet. Save a copy to keep your records safe.';

  @override
  String backupReminderDaysAgo(int days) {
    return 'Last backup was $days days ago. Export a fresh copy to stay protected.';
  }

  @override
  String get backupNow => 'Back up';

  @override
  String get dismissBackupReminder => 'Dismiss';

  @override
  String get googleDriveBackupHeading => 'Google Drive Cloud Backup';

  @override
  String get googleDriveBackupDesc =>
      'Store an end-to-end encrypted snapshot in your personal Google Drive app folder. Only you hold the passphrase; Google only sees encrypted data.';

  @override
  String get connectGoogleAccount => 'Connect Google Account';

  @override
  String get connectingGoogleAccount => 'Connecting Google account...';

  @override
  String get googleSignInCancelled =>
      'Google sign-in was cancelled or could not complete. Please try again.';

  @override
  String get disconnectGoogleAccount => 'Disconnect';

  @override
  String googleAccountConnected(String email) {
    return 'Connected: $email';
  }

  @override
  String get googleAccountDisconnected => 'Disconnected Google account.';

  @override
  String cloudBackupLastUpdated(String date) {
    return 'Last cloud backup: $date';
  }

  @override
  String get cloudBackupNoneFound => 'No Google Drive backup found yet.';

  @override
  String get backupToGoogleDrive => 'Back up to Google Drive';

  @override
  String get restoreFromGoogleDrive => 'Restore from Google Drive';

  @override
  String get uploadingToGoogleDrive =>
      'Encrypting & uploading to Google Drive...';

  @override
  String get downloadingFromGoogleDrive =>
      'Downloading & decrypting from Google Drive...';

  @override
  String get googleDriveBackupSaved =>
      'Encrypted backup uploaded to Google Drive.';

  @override
  String couldNotConnectGoogle(String error) {
    return 'Could not connect Google account: $error';
  }

  @override
  String couldNotUploadDriveBackup(String error) {
    return 'Could not upload to Google Drive: $error';
  }

  @override
  String couldNotRestoreDriveBackup(String error) {
    return 'Could not restore from Google Drive: $error';
  }

  @override
  String pacingSafeDaily(String amount) {
    return '$amount/day left';
  }

  @override
  String get pacingOnTrack => 'On track';

  @override
  String get pacingOverLimit => 'Over limit';

  @override
  String pacingAhead(String amount) {
    return '$amount under pace';
  }

  @override
  String pacingBehind(String amount) {
    return '$amount over pace';
  }

  @override
  String pacingTodayMarker(int elapsed, int total) {
    return 'Day $elapsed of $total';
  }

  @override
  String get calendarViewTooltip => 'Calendar view';

  @override
  String get listViewTooltip => 'List view';

  @override
  String get calendarNoActivityForDay =>
      'No transactions or bills on this day.';

  @override
  String get calendarUpcomingBillsSection => 'Upcoming bills';

  @override
  String get calendarTransactionsSection => 'Transactions';

  @override
  String get calendarDueBillBadge => 'Due bill';

  @override
  String get budgetHistoryHeading => 'Past Periods';

  @override
  String get budgetHistoryEmpty => 'No previous completed periods yet.';

  @override
  String get categoryCapOptional => 'Spending cap (optional)';

  @override
  String categoryCapLabel(String amount) {
    return 'Cap: $amount';
  }

  @override
  String categoryCapExceeded(String amount) {
    return 'Over cap by $amount';
  }

  @override
  String setCategoryCapTitle(String category) {
    return 'Set cap for $category';
  }

  @override
  String get clearCap => 'Clear cap';

  @override
  String get currencyLabel => 'Currency';

  @override
  String get currenciesAndRatesTitle => 'Currencies & Exchange Rates';

  @override
  String get currenciesAndRatesSubtitle =>
      'Manage exchange rates to KES for net worth';

  @override
  String rateToKesLabel(String currency) {
    return '1 $currency in KES';
  }

  @override
  String rateUpdated(String currency) {
    return 'Updated $currency rate';
  }

  @override
  String get autoDriveBackupTitle => 'Automatic Cloud Backup';

  @override
  String get autoDriveBackupDesc =>
      'Back up automatically to Google Drive when the app opens';

  @override
  String get autoDriveBackupFrequency => 'Backup frequency';

  @override
  String get autoDriveDaily => 'Daily';

  @override
  String get autoDriveWeekly => 'Weekly';

  @override
  String get autoDriveEnabled => 'Automatic Google Drive backup enabled.';

  @override
  String get autoDriveDisabled => 'Automatic Google Drive backup disabled.';

  @override
  String get deleteAction => 'Delete';

  @override
  String get deleteCloudBackup => 'Delete cloud backup';

  @override
  String get deleteCloudBackupTitle => 'Delete Google Drive backup?';

  @override
  String get deleteCloudBackupBody =>
      'This permanently deletes your encrypted backup file from your Google Drive app folder. Your local data on this device will not be affected.';

  @override
  String get cloudBackupDeleted => 'Google Drive backup deleted.';

  @override
  String couldNotDeleteDriveBackup(String error) {
    return 'Could not delete Google Drive backup: $error';
  }

  @override
  String get privacyPolicyTitle => 'Privacy Policy';

  @override
  String get termsConditionsTitle => 'Terms & Conditions';

  @override
  String get legalEffectiveDate => 'Effective: December 3, 2026';

  @override
  String get legalContactLabel => 'Developer contact: jahck31@gmail.com';

  @override
  String get privacySection1Title => '1. Offline-First Local Storage';

  @override
  String get privacySection1Body =>
      'All transactions, accounts, budgets, loans, Fuliza records, and savings goals are stored locally on your device in a private SQLite database. SmartPesa does not operate developer backend servers or collect your financial data.';

  @override
  String get privacySection2Title => '2. Zero SMS Permissions';

  @override
  String get privacySection2Body =>
      'SmartPesa never requests READ_SMS or RECEIVE_SMS permissions and never scans your SMS inbox in the background. When you share or paste an M-Pesa confirmation message, parsing runs strictly on-device in memory.';

  @override
  String get privacySection3Title =>
      '3. Optional Google Drive Backup & Limited Use';

  @override
  String get privacySection3Body =>
      'Connecting Google Drive is optional. When enabled, snapshots are encrypted on-device with AES-256-GCM (PBKDF2-HMAC-SHA256) before upload to your private Google Drive appDataFolder. Use of Google user data adheres strictly to the Google API Services User Data Policy (Limited Use). There are zero ads and zero analytics trackers.';

  @override
  String get privacySection4Title => '4. Permissions & Data Deletion';

  @override
  String get privacySection4Body =>
      'Optional biometric lock runs on-device via Android BiometricPrompt, and bill reminders use local notifications only. You can wipe all local data in Settings > Delete All Local Data, delete your cloud backup in Export & Backup > Delete cloud backup, or revoke Google access anytime at myaccount.google.com/permissions.';

  @override
  String get termsSection1Title => '1. License & Acceptance';

  @override
  String get termsSection1Body =>
      'SmartPesa is open-source software licensed under the MIT License. By installing or using SmartPesa, you agree to these Terms and Conditions and our Privacy Policy.';

  @override
  String get termsSection2Title => '2. Personal Budgeting Disclaimer';

  @override
  String get termsSection2Body =>
      'SmartPesa is a personal expense-tracking utility only and does not provide financial, credit, tax, investment, or legal advice. It is not a bank or payment service and is not affiliated with Safaricom PLC (M-Pesa / Fuliza) or any listed Kenyan bank or wallet.';

  @override
  String get termsSection3Title => '3. Passphrases & Backup Responsibility';

  @override
  String get termsSection3Body =>
      'Encrypted local and Google Drive backups use client-side AES-256-GCM encryption with no passphrase recovery. If you forget your passphrase, neither you nor the developer can recover that backup.';

  @override
  String get termsSection4Title => '4. Warranty, Liability & Governing Law';

  @override
  String get termsSection4Body =>
      'SmartPesa is provided \"AS IS\" without warranties of any kind. To the maximum extent permitted by law, the developer is not liable for indirect damages or data loss. These terms are governed by the laws of the Republic of Kenya.';

  @override
  String get settingsHelpSection => 'Help & Guide';

  @override
  String get settingsTutorialTitle => 'App Tutorial';

  @override
  String get settingsTutorialSubtitle =>
      'Step-by-step guide to M-Pesa, budgets & backups';

  @override
  String get settingsReplayOnboardingTitle => 'Replay Welcome Tour';

  @override
  String get settingsReplayOnboardingSubtitle =>
      'View the introduction slides again';

  @override
  String get settingsLegalSection => 'Legal & Privacy';

  @override
  String get settingsPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsTermsConditions => 'Terms & Conditions';

  @override
  String get settingsOpenSourceLicenses => 'Open-Source Licenses';

  @override
  String get settingsOpenSourceLicensesSub =>
      'MIT License & third-party packages';

  @override
  String get settingsDeleteAllData => 'Delete All Local Data';

  @override
  String get settingsDeleteAllDataSub =>
      'Erase all transactions, budgets, loans & goals';

  @override
  String get settingsDeleteAllDataConfirmTitle => 'Delete all local data?';

  @override
  String get settingsDeleteAllDataConfirmBody =>
      'This permanently deletes all transactions, custom accounts, budgets, loans, Fuliza records, and goals on this device, and disables automatic cloud backup. Default categories and M-Pesa/Cash accounts will be restored. Cloud backups on Google Drive are not deleted.';

  @override
  String get settingsAllLocalDataDeleted => 'All local data has been deleted.';

  @override
  String get moreAppTutorial => 'App Guide & Tutorial';

  @override
  String get moreAppTutorialSub =>
      'Learn how to track M-Pesa, budgets & backups';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboardingDone => 'Done';

  @override
  String get onboardingTutorialButton => 'How to Use (Tutorial)';

  @override
  String get onboardingChooseLanguage => 'Choose language';

  @override
  String get onboardingPage1Title => 'Take Control of Your Shillings';

  @override
  String get onboardingPage1Body =>
      'An offline-first M-Pesa and multi-currency budget tracker built for Kenya. Fast, private, and works without internet.';

  @override
  String get onboardingPage2Title => 'M-Pesa Entry Without SMS Access';

  @override
  String get onboardingPage2Body =>
      'Share any M-Pesa confirmation message directly to SmartPesa or batch-paste dozens at once. Fees and Fuliza drawdowns are extracted automatically.';

  @override
  String get onboardingZeroSmsBadge =>
      'Zero READ_SMS permissions — your inbox stays private';

  @override
  String get onboardingSampleSms =>
      'UK3QX11U87 Confirmed. Ksh 1,250.00 paid to NAIVAS SUPERMARKET on 3/12/26 at 10:15 AM. New M-PESA balance is Ksh 8,420.00.';

  @override
  String get onboardingPage3Title => 'Kenyan Banks, Budgets & Smart Pacing';

  @override
  String get onboardingPage3Body =>
      'Organize M-Pesa, Airtel Money, T-Kash, Cash, and 11 Kenyan banks. Build multi-category budgets, set category caps, and see your daily safe-to-spend pace.';

  @override
  String get onboardingPage4Title => 'Private, Encrypted & Always Yours';

  @override
  String get onboardingPage4Body =>
      'Protect your ledger with biometric lock, export CSVs anytime, or enable AES-256 encrypted backups to your own Google Drive app folder.';

  @override
  String get onboardingLegalNote =>
      'By continuing, you agree to our Terms & Conditions and Privacy Policy.';

  @override
  String get tutorialTitle => 'How to Use SmartPesa';

  @override
  String tutorialStepCounter(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get tutorialPrevious => 'Previous';

  @override
  String get tutorialProTipLabel => 'Pro Tip';

  @override
  String get tutorialCh1Chip => 'M-Pesa';

  @override
  String get tutorialCh1Title => '1. Add M-Pesa Messages in Seconds';

  @override
  String get tutorialCh1Summary =>
      'SmartPesa never reads your SMS inbox automatically. You choose what enters your ledger.';

  @override
  String get tutorialCh1Step1 =>
      'Long-press an M-Pesa SMS in Messages > tap Share > choose SmartPesa.';

  @override
  String get tutorialCh1Step2 =>
      'Or tap the Paste / Batch Paste button on Home or Transactions to import multiple messages at once.';

  @override
  String get tutorialCh1Step3 =>
      'Duplicates are blocked automatically by M-Pesa reference code, and payee rules auto-assign categories.';

  @override
  String get tutorialCh1Tip =>
      'You can also tap + anytime for manual entry with the built-in calculator keypad.';

  @override
  String get tutorialCh2Chip => 'Accounts';

  @override
  String get tutorialCh2Title => '2. Track Wallets, Banks & Currencies';

  @override
  String get tutorialCh2Summary =>
      'Keep accurate balances across M-Pesa, Airtel Money, T-Kash, Cash, and Kenyan banks.';

  @override
  String get tutorialCh2Step1 =>
      'Open More > Accounts to add bank or wallet accounts with official brand badges.';

  @override
  String get tutorialCh2Step2 =>
      'Pick KES, USD, EUR, GBP, UGX, or TZS per account — your total net worth converts to KES automatically.';

  @override
  String get tutorialCh2Step3 =>
      'Update offline exchange rates anytime in Settings > Currencies & Exchange Rates.';

  @override
  String get tutorialCh2Tip =>
      'Use Transfer when moving money between M-Pesa and your bank so it does not inflate spending.';

  @override
  String get tutorialCh3Chip => 'Budgets';

  @override
  String get tutorialCh3Title => '3. Smart Multi-Category Budgets';

  @override
  String get tutorialCh3Summary =>
      'Group related categories under one budget and know your safe daily spend.';

  @override
  String get tutorialCh3Step1 =>
      'Create an Overall budget or select multiple categories with optional per-category spending caps.';

  @override
  String get tutorialCh3Step2 =>
      'Pin up to 3 priority budgets to see live progress and pacing badges directly on Home.';

  @override
  String get tutorialCh3Step3 =>
      'Get instant 80% and 100% threshold alerts when an expense pushes a budget over its limit.';

  @override
  String get tutorialCh3Tip =>
      'Open any budget to inspect per-category breakdown bars and completed past periods.';

  @override
  String get tutorialCh4Chip => 'Splits & Calendar';

  @override
  String get tutorialCh4Title => '4. Split Receipts & Calendar View';

  @override
  String get tutorialCh4Summary =>
      'Keep mixed supermarket receipts accurate and spot upcoming bills on a monthly grid.';

  @override
  String get tutorialCh4Step1 =>
      'In Add Transaction, turn on Split across categories to divide one payment (with proportional M-Pesa fees).';

  @override
  String get tutorialCh4Step2 =>
      'On the Transactions tab, tap the Calendar icon to switch between list and monthly calendar views.';

  @override
  String get tutorialCh4Step3 =>
      'Tap any day on the calendar to review that day\'s transactions and upcoming recurring bills.';

  @override
  String get tutorialCh4Tip =>
      'Set recurring bills under More > Recurring Bills with notifications enabled so you never miss rent or tokens.';

  @override
  String get tutorialCh5Chip => 'Fuliza & Loans';

  @override
  String get tutorialCh5Title => '5. Fuliza, Loans & Savings Goals';

  @override
  String get tutorialCh5Summary =>
      'Stay on top of overdrafts, money owed to you, and savings targets.';

  @override
  String get tutorialCh5Step1 =>
      'Fuliza drawdowns and repayments link automatically from parsed M-Pesa messages under More > Fuliza.';

  @override
  String get tutorialCh5Step2 =>
      'Track money you lent or borrowed in More > Loans & Debts — including partial repayments and excess credits.';

  @override
  String get tutorialCh5Step3 =>
      'Create Savings Goals and log contributions to watch your progress toward targets.';

  @override
  String get tutorialCh5Tip =>
      'Check More > Bridge Charges to audit total transaction and Fuliza fees paid over time.';

  @override
  String get tutorialCh6Chip => 'Backups';

  @override
  String get tutorialCh6Title => '6. Lock & Encrypted Cloud Backups';

  @override
  String get tutorialCh6Summary =>
      'Protect your ledger on-device and back it up with end-to-end encryption.';

  @override
  String get tutorialCh6Step1 =>
      'Enable Biometric Lock and auto-lock timers in Settings to hide balances behind fingerprint or PIN.';

  @override
  String get tutorialCh6Step2 =>
      'Open More > Export & Backup to export CSVs or create a passphrase-protected AES-256 backup file.';

  @override
  String get tutorialCh6Step3 =>
      'Optionally connect your Google Account to save encrypted snapshots in your private Google Drive app folder.';

  @override
  String get tutorialCh6Tip =>
      'Store your backup passphrase safely — nobody can decrypt your backup without it.';

  @override
  String get possibleManualDuplicateBadge =>
      'Possible duplicate of manual entry';

  @override
  String fulizaImpliedDailyFees(String amount) {
    return 'Implied daily fees: $amount';
  }

  @override
  String fulizaTrueTotalCost(String amount) {
    return 'True Fuliza cost: $amount';
  }

  @override
  String get paybillDirectoryTitle => 'Paybill & Till Directory';

  @override
  String get morePaybillDirectorySub =>
      'Saved paybill numbers, tills & default categories';

  @override
  String get paybillDirectorySearchHint => 'Search merchant or paybill/till...';

  @override
  String get paybillDirectoryEmptyTitle => 'No saved paybills or tills yet';

  @override
  String get paybillDirectoryEmptyDesc =>
      'Import M-Pesa Paybill, Till, or Send Money SMS messages to populate your directory automatically.';

  @override
  String paybillAccountMeta(String account, int count, String amount) {
    return 'Acc: $account · $count txns · $amount';
  }

  @override
  String get assignCategory => 'Assign category';

  @override
  String copiedAccountNumber(String account) {
    return 'Copied $account';
  }

  @override
  String paybillDefaultCategorySaved(String name, String category) {
    return 'Default category for $name: $category';
  }

  @override
  String get copyAccountTooltip => 'Copy account number';

  @override
  String get discreetModeShowTooltip => 'Show balances';

  @override
  String get discreetModeHideTooltip => 'Hide balances';

  @override
  String get mpesaDriftTitle => 'M-Pesa balance drift detected';

  @override
  String mpesaDriftBody(String smsBalance, String appBalance, String diff) {
    return 'Latest M-Pesa SMS says $smsBalance, app says $appBalance (difference: $diff).';
  }

  @override
  String get mpesaDriftReconcile => 'Reconcile';

  @override
  String get airtelDriftTitle => 'Airtel Money balance drift detected';

  @override
  String airtelDriftBody(String smsBalance, String appBalance, String diff) {
    return 'Latest Airtel Money SMS says $smsBalance, app says $appBalance (difference: $diff).';
  }

  @override
  String get providerMpesa => 'M-Pesa';

  @override
  String get providerAirtelMoney => 'Airtel Money';

  @override
  String get insightsFeeDragTitle => 'M-Pesa & Fuliza Fees';

  @override
  String get insightsMpesaTariffs => 'Tariffs';

  @override
  String get insightsFulizaFees => 'Fuliza';

  @override
  String get insightsTotalFees => 'Total Fees';

  @override
  String insightsFeeTxnCount(int count) {
    return '$count fee-bearing transactions in this period';
  }

  @override
  String get termly => 'Termly (4 months)';

  @override
  String everyNTerms(int count) {
    return 'Every $count terms';
  }

  @override
  String goalMonthlyPaceHint(String amount) {
    return 'Save about $amount/month to hit your target on time';
  }

  @override
  String get goalTemplateSchoolFees => 'School Fees';

  @override
  String get goalTemplateEmergency => 'Emergency Fund';

  @override
  String get goalTemplateChama => 'Chama / SACCO';

  @override
  String get goalTemplateLand => 'Land / Plot';

  @override
  String get trySampleMpesaSms => 'Try sample M-Pesa SMS';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get thisMonthSuffix => 'this month';

  @override
  String get settingsNotifications => 'Notifications & Reminders';

  @override
  String get dailyReminderTitle => 'Daily Transaction Reminder';

  @override
  String get dailyReminderSheetDesc =>
      'Get a gentle nudge to log cash and M-Pesa spending before bed.';

  @override
  String get dailyReminderEnableLabel => 'Remind me daily';

  @override
  String get dailyReminderTimeLabel => 'Reminder time';

  @override
  String get dailyReminderChangeTime => 'Change';

  @override
  String get dailyReminderSmartSkipTitle => 'Skip if already logged today';

  @override
  String get dailyReminderSmartSkipSub =>
      'Automatically skips tonight\'s reminder once you record any transaction today';

  @override
  String get dailyReminderActionHint =>
      'Includes one-tap Add Entry and Paste M-Pesa notification buttons.';

  @override
  String get dailyReminderSendTest => 'Send test notification';

  @override
  String get dailyReminderTestSent => 'Test reminder sent';

  @override
  String get dailyReminderStatusOff => 'Off · Tap to set a daily logging nudge';

  @override
  String dailyReminderStatusOn(String time) {
    return 'Daily at $time';
  }

  @override
  String dailyReminderStatusOnSmart(String time) {
    return 'Daily at $time · Smart skip on';
  }

  @override
  String get dailyReminderNotifTitle => 'Log today\'s spending?';

  @override
  String get dailyReminderNotifBody =>
      'Take 30 seconds to add cash or paste any M-Pesa messages so your balance stays accurate.';

  @override
  String get dailyReminderActionAdd => 'Add Entry';

  @override
  String get dailyReminderActionPaste => 'Paste M-Pesa';

  @override
  String get dailyReminderOffBadge => 'Off';

  @override
  String get moreSectionCore => 'Core';

  @override
  String get moreSectionCategories => 'Categories';

  @override
  String get moreCoreAccountsSub => 'Wallets & banks';

  @override
  String get moreCoreInsightsSub => 'Trends & fees';

  @override
  String get moreCoreBackupSub => 'Drive & CSV';

  @override
  String get moreCoreSettingsSub => 'Theme, lock & currency';

  @override
  String get moreTabAll => 'All';

  @override
  String get moreTabFinance => 'Finance';

  @override
  String get moreTabToolsApp => 'Tools & App';

  @override
  String get moreSectionPlanning => 'Planning & Insights';

  @override
  String get moreMoneyDesc => 'Accounts, loans, Fuliza & bank fees';

  @override
  String get morePlanningDesc => 'Recurring bills, savings goals & analytics';

  @override
  String get moreOrganizeDesc => 'Categories & saved paybills/tills';

  @override
  String get moreAppDesc => 'Reminders, encrypted backups, settings & guide';

  @override
  String get moreExpandAll => 'Expand all';

  @override
  String get moreFoldAll => 'Fold all';

  @override
  String budgetCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets',
      one: '1 budget',
    );
    return '$_temp0';
  }

  @override
  String get budgetsSpentLabel => 'Spent';

  @override
  String get budgetsBudgetedLabel => 'Budgeted';

  @override
  String budgetsAllocatedAcross(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets',
      one: '1 budget',
    );
    return 'Allocated $amount across $_temp0';
  }

  @override
  String budgetsUnallocatedAmount(String amount) {
    return '$amount unallocated';
  }

  @override
  String get budgetsFullyAllocated => 'Fully allocated';

  @override
  String budgetsOverAllocatedBy(String amount) {
    return 'Category budgets exceed overall cap by $amount';
  }

  @override
  String budgetsIncludesUnbudgeted(String unbudgeted, String total) {
    return 'Includes $unbudgeted outside budgets · Total spent: $total';
  }

  @override
  String budgetsUnbudgetedExtra(String amount) {
    return '+ $amount outside category budgets';
  }

  @override
  String get budgetsOverlappingCategoriesHint =>
      'Shared categories counted once in total spent';

  @override
  String periodOverallTitle(String period) {
    return '$period Overall';
  }

  @override
  String get customBudgetsSummary => 'Custom Budgets Summary';

  @override
  String budgetStartsInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Starts in $days days',
      one: 'Starts in 1 day',
    );
    return '$_temp0';
  }

  @override
  String get budgetEndedBadge => 'Ended';

  @override
  String budgetSplitContribution(String total) {
    return 'Split share of $total';
  }

  @override
  String budgetExistingOverallHint(String period) {
    return 'You already have an active $period overall budget — totals will combine both.';
  }

  @override
  String budgetCapsExceedTotalWarning(String capsTotal, String budgetTotal) {
    return 'Category caps ($capsTotal) exceed total budget ($budgetTotal).';
  }

  @override
  String get budgetEndBeforeStartError =>
      'End date cannot be before start date';

  @override
  String budgetExceededByLabel(String amount) {
    return 'Exceeded by $amount';
  }

  @override
  String get budgetOverallTag => 'Overall';

  @override
  String get insightsCoachTitle => 'Spending Coach';

  @override
  String insightsSavedRateBadge(int pct) {
    return 'Saved $pct%';
  }

  @override
  String insightsShowMoreSuggestions(int count) {
    return 'Show $count more';
  }

  @override
  String get insightsShowFewerSuggestions => 'Show fewer';

  @override
  String get insightsActionStartSaving => 'Start saving';

  @override
  String get insightsActionAddSavings => 'Add savings';

  @override
  String get insightsActionReviewBudget => 'Review budget';

  @override
  String get insightsActionSetBudget => 'Set budget';

  @override
  String get insightsActionViewFuliza => 'View Fuliza';

  @override
  String get insightsActionReviewTxns => 'Review entries';

  @override
  String get insightsCoachDeficitTitle => 'Spending exceeds income';

  @override
  String insightsCoachDeficitBody(String amount, int pct) {
    return 'You\'ve spent $amount more than you earned ($pct% of income). Review non-essential spending to protect your balance.';
  }

  @override
  String insightsCoachOverBudgetTitle(String name) {
    return '$name is over budget';
  }

  @override
  String insightsCoachOverBudgetBody(String amount, int pct) {
    return 'You exceeded this budget by $amount ($pct% used). Trim spending or adjust the limit.';
  }

  @override
  String insightsCoachOverBudgetMultiBody(String amount, int pct, int count) {
    return 'You exceeded this budget by $amount ($pct% used). $count budgets are currently over limit.';
  }

  @override
  String insightsCoachOverCapTitle(String name) {
    return '$name cap exceeded';
  }

  @override
  String insightsCoachOverCapBody(String amount) {
    return 'You are $amount over your category cap. Watch remaining spend in this budget.';
  }

  @override
  String get insightsCoachFulizaTitle => 'Active Fuliza balance';

  @override
  String insightsCoachFulizaBody(String amount) {
    return 'You owe $amount on Fuliza. Repaying early cuts daily maintenance fees.';
  }

  @override
  String insightsCoachCatSpikeTitle(String name, int pct) {
    return '$name is up $pct%';
  }

  @override
  String insightsCoachCatSpikeBody(String amount, String name, String total) {
    return 'You spent $amount more on $name than last period ($total total). Check if this is a one-off or a habit.';
  }

  @override
  String insightsCoachConcentrationTitle(String name, int pct) {
    return '$name takes $pct% of spend';
  }

  @override
  String insightsCoachConcentrationBody(String amount, String name) {
    return '$amount went to $name. Setting a dedicated cap here can keep your month balanced.';
  }

  @override
  String get insightsCoachNoSavingsSurplusTitle => 'No savings set aside yet';

  @override
  String insightsCoachNoSavingsSurplusBody(String surplus, String suggested) {
    return 'You have a $surplus surplus this period with no savings goal. Try putting aside $suggested (up to 20% of income).';
  }

  @override
  String get insightsCoachNoGoalsTitle => 'Start your first savings goal';

  @override
  String get insightsCoachNoGoalsBody =>
      'You don\'t have any savings recorded yet. Even a small emergency fund helps avoid Fuliza and loans.';

  @override
  String get insightsCoachNoPeriodSavingsSurplusTitle =>
      'Put your surplus to work';

  @override
  String insightsCoachNoPeriodSavingsSurplusBody(String surplus) {
    return 'You have $surplus left over this period, but nothing added to savings yet. Consider topping up your goals.';
  }

  @override
  String insightsCoachNoPeriodSavingsSurplusGoalBody(
      String surplus, String name) {
    return 'You have $surplus left over this period. Consider putting some toward $name.';
  }

  @override
  String get insightsCoachNoPeriodSavingsTitle => 'No savings recorded yet';

  @override
  String get insightsCoachNoPeriodSavingsBody =>
      'Even small, consistent deposits keep your savings goals moving forward.';

  @override
  String insightsCoachNoPeriodSavingsGoalBody(String name) {
    return 'Even a small deposit helps keep $name moving forward.';
  }

  @override
  String insightsCoachLowSavingsTitle(int pct) {
    return 'Savings rate is $pct%';
  }

  @override
  String insightsCoachLowSavingsBody(String amount) {
    return 'You saved $amount this period. Aiming for 10–20% of income builds a stronger safety net.';
  }

  @override
  String insightsCoachFeeDragTitle(String amount) {
    return 'Fees cost you $amount';
  }

  @override
  String insightsCoachFeeDragBody(int pct, int count) {
    return 'M-Pesa and Fuliza fees made up $pct% of spending across $count transactions. Batching transfers can cut costs.';
  }

  @override
  String get insightsCoachFeeDragSimpleBody =>
      'M-Pesa and Fuliza fees are reducing your cashflow. Batching transfers and clearing Fuliza early can cut costs.';

  @override
  String insightsCoachSpendSpikeTitle(int pct) {
    return 'Total spending is up $pct%';
  }

  @override
  String insightsCoachSpendSpikeBody(String amount) {
    return 'You spent $amount more than the previous period. Check your top categories to spot the increase.';
  }

  @override
  String insightsCoachUncatTitle(int count) {
    return '$count uncategorized entries';
  }

  @override
  String insightsCoachUncatBody(String amount, int pct) {
    return '$amount ($pct% of spend) isn\'t categorized yet. Tagging entries gives you sharper insights.';
  }

  @override
  String get insightsCoachNoBudgetsTitle => 'Track spending with a budget';

  @override
  String insightsCoachNoBudgetsBody(String amount) {
    return 'You spent $amount without an active budget. Set a monthly limit to stay ahead of overspending.';
  }

  @override
  String insightsCoachStrongSavingsTitle(int pct) {
    return 'Great job saving $pct%!';
  }

  @override
  String insightsCoachStrongSavingsBody(String amount) {
    return 'You set aside $amount this period while staying cashflow positive. Keep the momentum going.';
  }

  @override
  String insightsCoachSpendDownTitle(int pct) {
    return 'Spending is down $pct%';
  }

  @override
  String insightsCoachSpendDownBody(String amount) {
    return 'You spent $amount less than the previous period. Consider moving that difference into savings.';
  }

  @override
  String get insightsCoachHealthyTitle => 'Your spending looks healthy';

  @override
  String get insightsCoachHealthyBody =>
      'No overspending alerts right now. Keep logging transactions to stay on top of your goals.';

  @override
  String get editionPlayBadge => 'Play';

  @override
  String get editionFullBadge => 'Full';

  @override
  String get privacySection2TitleFull =>
      '2. Optional On-Demand SMS Reading (Full Edition)';

  @override
  String get privacySection2BodyFull =>
      'The Full edition requests READ_SMS only when you open SMS Inbox Import and tap Grant SMS Access. It never listens for incoming SMS in the background (no RECEIVE_SMS permission), parses M-Pesa and Airtel Money messages strictly on-device, and never sends SMS text to any server.';

  @override
  String get smsInboxTitle => 'SMS Inbox Import';

  @override
  String get smsInboxScanAction => 'Scan SMS Inbox';

  @override
  String get moreSmsInboxSub => 'Pick & import M-Pesa or Airtel SMS';

  @override
  String get smsInboxPermissionTitle => 'Import M-Pesa & Airtel Money SMS';

  @override
  String get smsInboxPermissionBody =>
      'SmartPesa Full can scan your SMS inbox on-device so you can pick exactly which M-Pesa and Airtel Money messages to import. Nothing leaves your phone, and there is no background SMS listener.';

  @override
  String get smsInboxGrantAndScan => 'Grant SMS Access & Scan';

  @override
  String get smsInboxRestrictedTitle => 'SMS Access Needs Settings Approval';

  @override
  String get smsInboxRestrictedBody =>
      'Because this APK was installed outside Google Play, Android 13+ may block SMS access until you allow restricted settings.\n\n1. Tap Open App Settings below.\n2. Tap the ⋮ menu (top-right) > Allow restricted settings.\n3. Open Permissions > SMS > Allow, then return and tap Scan Again.';

  @override
  String get smsInboxOpenSettings => 'Open App Settings';

  @override
  String get smsInboxScanAgain => 'Scan Again';

  @override
  String get smsInboxUnsupportedTitle => 'Not Available in Play Edition';

  @override
  String get smsInboxUnsupportedBody =>
      'This Play Store edition does not include SMS inbox permissions. Use Share-to-SmartPesa or Paste to import M-Pesa and Airtel Money messages.';

  @override
  String get smsInboxScanning => 'Scanning messages on-device…';

  @override
  String get smsInboxRefresh => 'Refresh';

  @override
  String get smsInboxShowHidden => 'Show hidden messages';

  @override
  String smsInboxRestoredHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restored $count hidden messages',
      one: 'Restored 1 hidden message',
      zero: 'No hidden messages to restore',
    );
    return '$_temp0';
  }

  @override
  String get smsInboxWindow7d => '7 days';

  @override
  String get smsInboxWindow30d => '30 days';

  @override
  String get smsInboxWindow90d => '90 days';

  @override
  String get smsInboxWindowAll => 'All';

  @override
  String get smsInboxProviderMpesa => 'M-Pesa';

  @override
  String get smsInboxProviderAirtel => 'Airtel Money';

  @override
  String get smsInboxSearchHint => 'Search payee, ref, or message…';

  @override
  String smsInboxNewCount(int count) {
    return '$count new';
  }

  @override
  String smsInboxImportedCount(int count) {
    return '$count imported';
  }

  @override
  String smsInboxHiddenCount(int count) {
    return '$count hidden';
  }

  @override
  String smsInboxSkippedCount(int count) {
    return '$count skipped non-financial';
  }

  @override
  String get smsInboxImportedBadge => 'Imported';

  @override
  String smsInboxSelectAll(int count) {
    return 'Select all ($count)';
  }

  @override
  String get smsInboxClearSelection => 'Clear selection';

  @override
  String smsInboxImportSelected(int count) {
    return 'Import Selected ($count)';
  }

  @override
  String get smsInboxEditAndSave => 'Edit & Save';

  @override
  String get smsInboxHide => 'Hide';

  @override
  String get smsInboxRawMessage => 'Raw SMS message';

  @override
  String smsInboxFeeLabel(String fee) {
    return 'Fee: $fee';
  }

  @override
  String get smsInboxEmptyTitle => 'No matching messages';

  @override
  String get smsInboxEmptyBody =>
      'Try expanding the date window, clearing your filters, or showing already-imported messages.';

  @override
  String smsInboxErrorRead(String error) {
    return 'Could not read SMS inbox: $error';
  }

  @override
  String get smsInboxHiddenToast => 'Message hidden from SMS Inbox Import';

  @override
  String smsInboxImportResult(int count, int skipped) {
    return 'Imported $count ($skipped skipped)';
  }
}
