# Graph Report - upsi_accounting  (2026-12-13)

## Corpus Check
- 279 files · ~157,058 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 67 file(s) not represented in the graph (top: (none) 10, .xml 9, .ttf 9)

## Summary
- 6168 nodes · 8643 edges · 178 communities (153 shown, 25 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 26 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `4676201f`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- L10n Base Strings
- L10n English Strings
- L10n Malay Strings
- Color Constants
- Spacing Sizer
- Statement Models
- Auth Pages & Gates
- Custom Text Field
- Report Models
- journal_page.dart
- POS ViewModel
- Company Setup Gate
- Sales Models
- expense_categories_page.dart
- Util Helpers
- Sell & Checkout Pages
- Journal Entry Model
- app_select.dart
- Sales Tests
- Journal Entry Form VM
- Inventory Tests
- Team Tests
- Guided Entry VM
- Spend & Expense Categories UI
- Onboarding VM
- Expense Tests
- macOS Runner & Plugins
- Account Model & Enums
- Buy Stock VM
- Dashboard VM
- Expense Form VM
- Journal Form Page
- Financial Statements Pages
- Alert Dialog Widget
- Stock VM
- Shop Tests
- Year-End Closing VM
- Expenses List VM
- Linux Runner
- Inventory Models
- Report PDF Export
- Date Picker & Journal Tests
- Accounts & Report Page Tests
- Owner Money VM
- Account Form Dialog
- app_toggles.dart
- Expanded Button Widget
- custom_page_route.dart
- Report Widgets
- app_menu.dart
- Windows CI Workflow
- Expense Models
- package:upsi_accounting/app/model/network/my_response.dart
- Admin Tests
- home_shell.dart
- Journal List VM
- Journal Repository
- Statement Sheets
- Dashboard & Shell Tests
- User Dashboard Page
- Period Report VM
- Auth & Company Tests
- Chart of Accounts Page
- Stock Page
- Chart of Accounts VM
- Company VM
- Model & PDF Tests
- Ledger VM
- Admin Users Page
- State
- Journal Line Row
- Members & Audit Log VMs
- Theme & Field Label
- Form Fields
- Trial Balance VM
- base_services.dart
- responsive.dart
- Error Model
- Recipe VM
- Payment Methods VM
- ../../../l10n/l10n.dart
- account_repository.dart
- Win32 Window Impl
- Report VM Tests
- Inventory Widgets
- Windows Flutter Window
- Auth VM
- Expense Categories VM
- Menu Page
- Admin Users VM
- Expense Form Page
- Team Models
- Ledger Page
- Company Model & Permissions
- team_repository.dart
- shop_services.dart
- Members Page
- Admin Account VM
- Money Field
- CompanyViewModel
- Journal VM Tests
- package:provider/provider.dart
- guided_entry_page.dart
- Journal Entry Card
- App Init & Supabase
- Admin Models
- Inventory Repository
- account_tile.dart
- Chart of Accounts Tests
- Pubspec Dependencies
- Auth Repository
- Report Repository
- Sales Services
- AccountSubtype
- trial_balance_page.dart
- Products VM
- Win32 Window API
- Spend Widgets
- Payment Method Model
- AccountType
- app_date_picker.dart
- BurgerBoss Plan: UI & RPCs
- Windows Runner Main
- Sales Repository
- Expense Services
- ReportPdf
- Audit Log Page
- MVVM Pattern Doc
- Expense Repository
- BurgerBoss Plan: Ops Tables
- CustomTextFormField
- Sales Report VM
- Inventory Services
- buy_stock_page.dart
- BurgerBoss Plan: Chart of Accounts
- Native CMake Build
- Shop Repository
- Web Manifest
- ../../model/account/account_model.dart
- Admin Repository
- Expense Labels
- Journal Services
- Launcher Icons Config
- Win32 Message Types
- Project Toolchain Rules
- Windows Plugin Registrant
- Pubspec Flutter Assets
- ../../model/sales/sales_models.dart
- Pubspec Metadata
- BurgerBoss Plan: Screens
- Date Helpers
- AppLocalizations Delegate
- Shop Labels
- App Config Flags
- Web Icon Config
- Lint Options
- Dev Dependencies
- Windows Icon Config
- .Create
- Android MainActivity
- owner_money_page.dart
- Admin Access Test Script
- Web Entry Bootstrap
- iOS Launch Assets
- Project README
- JournalRepository
- receipts_permission/run.sh

## God Nodes (most connected - your core abstractions)
1. `CompanyViewModel` - 93 edges
2. `BaseStatefulState` - 39 edges
3. `BaseStatefulPage` - 38 edges
4. `AuthViewModel` - 34 edges
5. `ErrorModel` - 31 edges
6. `BaseViewModel` - 30 edges
7. `Win32Window` - 27 edges
8. `PosViewModel` - 17 edges
9. `AccountViewModel` - 17 edges
10. `ChartOfAccountsViewModel` - 17 edges

## Surprising Connections (you probably didn't know these)
- `Migration B: operations core tables` --conceptually_related_to--> `supabase/migrations applied in filename order`  [INFERRED]
  docs/burgerboss_plan.md → CLAUDE.md
- `APPLY_STANDARD_SETTINGS (Windows)` --semantically_similar_to--> `APPLY_STANDARD_SETTINGS (Linux)`  [INFERRED] [semantically similar]
  windows/CMakeLists.txt → linux/CMakeLists.txt
- `flutter_assemble target (Windows)` --semantically_similar_to--> `flutter_assemble target (Linux)`  [INFERRED] [semantically similar]
  windows/flutter/CMakeLists.txt → linux/flutter/CMakeLists.txt
- `gen-l10n en/ms localization` --semantically_similar_to--> `context.l10n / S.current strings`  [INFERRED] [semantically similar]
  CLAUDE.md → docs/viewmodel_provider_pattern.md
- `FakeReportRepository` --inherits--> `ReportRepository`  [EXTRACTED]
  test/viewmodel/report_view_models_test.dart → lib/app/repository/report_repository.dart

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Operational RPCs that post journal entries** — docs_burgerboss_plan_record_sale, docs_burgerboss_plan_void_sale, docs_burgerboss_plan_record_expense, docs_burgerboss_plan_record_stock_purchase, docs_burgerboss_plan_record_stock_adjustment, docs_burgerboss_plan_record_owner_transaction, docs_burgerboss_plan_setup_opening_balances [EXTRACTED 1.00]
- **MVVM layer stack (View-ViewModel-Repository-Services-MyResponse)** — docs_viewmodel_provider_pattern_base_stateful_page, docs_viewmodel_provider_pattern_base_view_model, docs_viewmodel_provider_pattern_repository_layer, docs_viewmodel_provider_pattern_base_services, docs_viewmodel_provider_pattern_my_response [EXTRACTED 1.00]
- **Windows native build pipeline** — windows_cmakelists_upsi_accounting_project, windows_runner_cmakelists_runner_executable, windows_flutter_cmakelists_flutter_wrapper_app, windows_flutter_cmakelists_flutter_assemble [EXTRACTED 1.00]

## Communities (178 total, 25 thin omitted)

### Community 0 - "L10n Base Strings"
Cohesion: 0.00
Nodes (698): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+690 more)

### Community 1 - "L10n English Strings"
Cohesion: 0.00
Nodes (690): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+682 more)

### Community 2 - "L10n Malay Strings"
Cohesion: 0.00
Nodes (690): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+682 more)

### Community 3 - "Color Constants"
Cohesion: 0.01
Nodes (144): actionButtonBg, actionCriticalDefault, actionCriticalDisabled, actionCriticalHovered, actionCriticalPressed, actionPrimaryDefault, actionPrimaryDisabled, actionPrimaryHovered (+136 more)

### Community 4 - "Spacing Sizer"
Cohesion: 0.02
Nodes (92): AppSizer, none, sp1, sp10, sp100, sp105, sp11, sp110 (+84 more)

### Community 5 - "Statement Models"
Cohesion: 0.03
Nodes (71): accountId, activity, adjusted, adjustment, amount, asOf, balances, capitalBeforeProfit (+63 more)

### Community 6 - "Auth Pages & Gates"
Cohesion: 0.04
Nodes (48): providerAssets, AdminHomePage, badge, build, _ChoiceCard, hint, icon, onTap (+40 more)

### Community 7 - "Custom Text Field"
Cohesion: 0.03
Nodes (56): CustomTextFormFieldTheme, autoCorrect, autofillHints, autofocus, autoFormatLeadingDecimal, autoValidateMode, _border, build (+48 more)

### Community 8 - "Report Models"
Cohesion: 0.03
Nodes (60): accountId, _activity, amount, asOf, assets, balance, broughtDown, cashIn (+52 more)

### Community 9 - "journal_page.dart"
Cohesion: 0.08
Nodes (27): appbar, body, _confirm, createState, _entries, _filters, floatingActionButton, initState (+19 more)

### Community 10 - "POS ViewModel"
Cohesion: 0.05
Nodes (56): accounts, _act, add, addPayment, cardPayout, checkout, clearCart, companyId (+48 more)

### Community 11 - "Company Setup Gate"
Cohesion: 0.07
Nodes (28): AppShadTheme, theme, build, HubItem, HubList, appbar, body, createState (+20 more)

### Community 12 - "Sales Models"
Cohesion: 0.04
Nodes (46): accountId, amount, average, CartLine, categoryId, count, date, discount (+38 more)

### Community 13 - "expense_categories_page.dart"
Cohesion: 0.04
Nodes (50): ErrorModel, appbar, body, _canEdit, createState, _edit, ExpenseCategoriesPage, _ExpenseCategoriesPageState (+42 more)

### Community 14 - "Util Helpers"
Cohesion: 0.04
Nodes (57): Conversion, copyToClipboard, CustomTextInputFormatter, decimalPlace, DynamicParsing, EmailValidator, formatBytesInBinary, formatBytesInDecimal (+49 more)

### Community 15 - "Sell & Checkout Pages"
Cohesion: 0.06
Nodes (38): appbar, body, CheckoutPage, _CheckoutPageState, _complete, createState, open, _paymentsVersion (+30 more)

### Community 16 - "Journal Entry Model"
Cohesion: 0.05
Nodes (39): accountCode, accountId, accountName, canReverse, copyWith, credit, date, debit (+31 more)

### Community 17 - "app_select.dart"
Cohesion: 0.07
Nodes (26): AppSelect, _AppSelectState, build, computeMaxIntrinsicHeight, computeMaxIntrinsicWidth, computeMinIntrinsicHeight, computeMinIntrinsicWidth, _controller (+18 more)

### Community 18 - "Sales Tests"
Cohesion: 0.05
Nodes (35): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+27 more)

### Community 19 - "Journal Entry Form VM"
Cohesion: 0.07
Nodes (40): accounts, addLine, companyId, _accounts, _existingId, isEdit, _journal, loadAccounts (+32 more)

### Community 20 - "Inventory Tests"
Cohesion: 0.05
Nodes (31): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+23 more)

### Community 21 - "Team Tests"
Cohesion: 0.05
Nodes (26): main, c, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget (+18 more)

### Community 22 - "Guided Entry VM"
Cohesion: 0.05
Nodes (36): GuidedTemplateLabel, _account, _accounts, amount, canSave, _cash, companyId, creditAllowed (+28 more)

### Community 23 - "Spend & Expense Categories UI"
Cohesion: 0.13
Nodes (19): appbar, body, build, _cancel, _canEdit, createState, _details, floatingActionButton (+11 more)

### Community 24 - "Onboarding VM"
Cohesion: 0.08
Nodes (35): _accounts, back, code, companyId, finish, group, matches, next (+27 more)

### Community 25 - "Expense Tests"
Cohesion: 0.06
Nodes (27): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+19 more)

### Community 26 - "macOS Runner & Plugins"
Cohesion: 0.06
Nodes (17): app_links, Cocoa, file_selector_macos, Flutter, FlutterMacOS, Foundation, AppDelegate, RunnerTests (+9 more)

### Community 27 - "Account Model & Enums"
Cohesion: 0.05
Nodes (31): AccountDraft, AccountModel, activity, BalanceSide, CashFlowActivity, code, copyWith, credit (+23 more)

### Community 28 - "Buy Stock VM"
Cohesion: 0.09
Nodes (30): accounts, addItem, companyId, _accounts, _inventory, removeLine, save, setCost (+22 more)

### Community 29 - "Dashboard VM"
Cohesion: 0.10
Nodes (31): PeriodActivityModel, _inventory, _journal, load, recentCount, _reports, reset, _state (+23 more)

### Community 30 - "Expense Form VM"
Cohesion: 0.09
Nodes (29): accounts, companyId, _accounts, _expenses, save, setAmount, setCategory, setDate (+21 more)

### Community 31 - "Journal Form Page"
Cohesion: 0.08
Nodes (23): appbar, body, _bottomBar, _confirmPost, createState, _description, _descriptionFocus, dispose (+15 more)

### Community 32 - "Financial Statements Pages"
Cohesion: 0.08
Nodes (25): appbar, body, createState, dispose, FinancialStatementsPage, _FinancialStatementsPageState, initialTab, initState (+17 more)

### Community 33 - "Alert Dialog Widget"
Cohesion: 0.06
Nodes (32): actions, AppAlertDialog, _AppAlertDialogState, build, _buildActions, _buildBody, _buildHeader, cancelButtonText (+24 more)

### Community 34 - "Stock VM"
Cohesion: 0.09
Nodes (30): accounts, _act, companyId, _accounts, _inventory, load, movements, paySupplier (+22 more)

### Community 35 - "Shop Tests"
Cohesion: 0.07
Nodes (21): c, company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget (+13 more)

### Community 36 - "Year-End Closing VM"
Cohesion: 0.09
Nodes (28): _accounts, capitalCode, close, companyId, incomeSummaryCode, _loadPreview, _reports, selectYear (+20 more)

### Community 37 - "Expenses List VM"
Cohesion: 0.09
Nodes (29): accounts, expenses, _act, companyId, _accounts, _expenses, load, moveMonth (+21 more)

### Community 38 - "Linux Runner"
Cohesion: 0.08
Nodes (13): fl_register_plugins(), main(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line(), my_application_new() (+5 more)

### Community 39 - "Inventory Models"
Cohesion: 0.06
Nodes (31): accountId, avgUnitCost, copyWith, count, date, format, fromJson, id (+23 more)

### Community 40 - "Report PDF Export"
Cohesion: 0.06
Nodes (27): _balance, _check, companyName, _date, _document, financialStatements, _grey, _highlight (+19 more)

### Community 41 - "Date Picker & Journal Tests"
Cohesion: 0.06
Nodes (20): _amount, company, ensureVisible, enterText, field, load, main, _pickAccount (+12 more)

### Community 42 - "Accounts & Report Page Tests"
Cohesion: 0.12
Nodes (9): company, companyRepo, load, main, _pump, pumpAndSettle, pumpWidget, role (+1 more)

### Community 43 - "Owner Money VM"
Cohesion: 0.09
Nodes (28): accountName, _accounts, companyId, credit, debit, EntryPreviewLine, save, setAmount (+20 more)

### Community 44 - "Account Form Dialog"
Cohesion: 0.07
Nodes (27): account, AccountFormDialog, _AccountFormDialogState, build, _cashFlowActivity, _code, _codeFocus, createState (+19 more)

### Community 45 - "app_toggles.dart"
Cohesion: 0.07
Nodes (19): App, build, home, AppChoiceChip, avatar, build, label, onSelected (+11 more)

### Community 46 - "Expanded Button Widget"
Cohesion: 0.07
Nodes (26): ExpandedButtonTheme, backgroundColor, borderColor, build, _controller, createState, disable, dispose (+18 more)

### Community 47 - "custom_page_route.dart"
Cohesion: 0.25
Nodes (3): CustomPageRouteTwo, customTransitionDuration, transitionDuration

### Community 48 - "Report Widgets"
Cohesion: 0.05
Nodes (41): _UserTile, AppProviders, alignEnd, amount, AmountCell, asOf, BalanceCheck, bold (+33 more)

### Community 49 - "app_menu.dart"
Cohesion: 0.07
Nodes (24): accentColor, accentSurface, amount, build, footnote, highlighted, icon, label (+16 more)

### Community 50 - "Windows CI Workflow"
Cohesion: 0.07
Nodes (28): runs-on, steps, timeout-minutes, concurrency, cancel-in-progress, group, SUPABASE_PUBLISHABLE_KEY, SUPABASE_URL (+20 more)

### Community 51 - "Expense Models"
Cohesion: 0.06
Nodes (31): accountId, amount, bytes, categoryId, contentType, date, ExpenseCategoryModel, ExpenseStatus (+23 more)

### Community 52 - "package:upsi_accounting/app/model/network/my_response.dart"
Cohesion: 0.08
Nodes (15): company, load, main, _period, _pump, pumpAndSettle, pumpWidget, capital (+7 more)

### Community 53 - "Admin Tests"
Cohesion: 0.07
Nodes (17): ensureVisible, main, _pump, pumpAndSettle, pumpWidget, tap, _tap, account (+9 more)

### Community 54 - "home_shell.dart"
Cohesion: 0.12
Nodes (10): build, createState, HomeShell, _HomeShellState, _index, _page, _roleTabs, _Tab (+2 more)

### Community 55 - "Journal List VM"
Cohesion: 0.11
Nodes (23): deleteDraft, load, loadMore, post, _repository, reset, reverse, setFilter (+15 more)

### Community 56 - "Journal Repository"
Cohesion: 0.09
Nodes (20): EntryType, date, deleteDraft, description, getEntries, getEntry, id, JournalFilter (+12 more)

### Community 57 - "Statement Sheets"
Cohesion: 0.09
Nodes (25): bold, cashFlows, changesInEquity, doubleRule, financialPosition, indent, inner, l10n (+17 more)

### Community 58 - "Dashboard & Shell Tests"
Cohesion: 0.09
Nodes (14): company, journal, load, main, pumpAndSettle, _pumpAt, pumpWidget, sizes (+6 more)

### Community 59 - "User Dashboard Page"
Cohesion: 0.09
Nodes (20): appbar, body, _buyStock, createState, initState, _monthCard, _ownerMoney, _recentList (+12 more)

### Community 60 - "Period Report VM"
Cohesion: 0.10
Nodes (23): CashFlowStatement, FinancialStatements, WorksheetModel, _clampToYear, companyId, fiscalYearStartMonth, load, _repository (+15 more)

### Community 61 - "Auth & Company Tests"
Cohesion: 0.08
Nodes (22): CompanyRepository, anonymousCalls, anonymousResult, changes, createCompany, createResult, _dummy, FakeCompanyRepository (+14 more)

### Community 62 - "Chart of Accounts Page"
Cohesion: 0.10
Nodes (22): appbar, body, ChartOfAccountsPage, _ChartOfAccountsPageState, _confirmDelete, createState, dispose, floatingActionButton (+14 more)

### Community 63 - "Stock Page"
Cohesion: 0.11
Nodes (22): appbar, body, build, _buy, _can, _canEdit, _count, createState (+14 more)

### Community 64 - "Chart of Accounts VM"
Cohesion: 0.11
Nodes (22): delete, _finishSave, load, loadTemplates, _repository, reset, save, setActive (+14 more)

### Community 65 - "Company VM"
Cohesion: 0.12
Nodes (19): create, join, load, _repository, reset, _state, _updateState, can (+11 more)

### Community 66 - "Model & PDF Tests"
Cohesion: 0.06
Nodes (15): main, expectPdf, main, adjustedRows, main, tb, unadjustedRows, yearEnd (+7 more)

### Community 67 - "Ledger VM"
Cohesion: 0.11
Nodes (22): LedgerModel, accounts, companyId, _accounts, _load, refresh, _reports, selectAccount (+14 more)

### Community 68 - "Admin Users Page"
Cohesion: 0.09
Nodes (25): _actionLabel, actions, _actionsFor, appbar, body, build, _confirm, createState (+17 more)

### Community 69 - "State"
Cohesion: 0.13
Nodes (20): AccountGate, _AccountGateState, AuthGate, _AuthGateState, QtyField, _QtyFieldState, _AccountPickerSheet, _AccountPickerSheetState (+12 more)

### Community 70 - "Journal Line Row"
Cohesion: 0.09
Nodes (20): JournalLineDraft, account, accounts, _amountField, build, compact, createState, _credit (+12 more)

### Community 71 - "Members & Audit Log VMs"
Cohesion: 0.09
Nodes (19): TeamRepository, GetOrNull, companyId, entries, isLoading, load, _team, companyId (+11 more)

### Community 72 - "Theme & Field Label"
Cohesion: 0.10
Nodes (13): AppTheme, defaultTheme, getDefaultInputBorder, getErrorInputBorder, build, fieldInfo, FieldLabel, FieldLabelNew (+5 more)

### Community 73 - "Form Fields"
Cohesion: 0.06
Nodes (30): format, fromJson, _input, maxCents, Money, parse, parseSigned, toInput (+22 more)

### Community 74 - "Trial Balance VM"
Cohesion: 0.13
Nodes (19): TrialBalanceModel, companyId, load, _repository, setAsOf, setHideZero, setMode, _state (+11 more)

### Community 75 - "base_services.dart"
Cohesion: 0.08
Nodes (22): AdminServices, listUsers, myAccount, setAdmin, setStatus, AuthServices, authStateChanges, signIn (+14 more)

### Community 76 - "responsive.dart"
Cohesion: 0.04
Nodes (31): build, child, designSize, expanded, fontSizeResolver, fromWidth, isCompact, isExpanded (+23 more)

### Community 77 - "Error Model"
Cohesion: 0.10
Nodes (19): code, errorMessage, errorMessageOf, forbidden, hashCode, HttpErrorCode, isUrgent, none (+11 more)

### Community 78 - "Recipe VM"
Cohesion: 0.06
Nodes (34): ProductModel, InventoryRepository, add, companyId, cost, costOf, _inventory, isLoading (+26 more)

### Community 79 - "Payment Methods VM"
Cohesion: 0.12
Nodes (17): ShopRepository, accounts, companyId, _accounts, load, _save, setAccount, setActive (+9 more)

### Community 80 - "../../../l10n/l10n.dart"
Cohesion: 0.05
Nodes (28): appbar, body, BooksPage, _BooksPageState, createState, _push, appbar, createState (+20 more)

### Community 81 - "account_repository.dart"
Cohesion: 0.10
Nodes (17): AccountTemplateModel, createAccount, deleteAccount, getAccounts, getTemplates, _mapError, _services, setActive (+9 more)

### Community 82 - "Win32 Window Impl"
Cohesion: 0.13
Nodes (7): Win32Window::GetClientArea(), Win32Window::GetHandle(), Win32Window::Show(), EnableNonClientDpiScaling, WindowClassRegistrar, class_registered_, instance_

### Community 83 - "Report VM Tests"
Cohesion: 0.10
Nodes (17): cashFlowResult, closeFiscalYear, closeResult, fiscalYears, getCashFlow, getFiscalYears, getLedger, getPeriodActivity (+9 more)

### Community 84 - "Inventory Widgets"
Cohesion: 0.10
Nodes (19): StockUnit, ConvertBytes, build, _c, createState, dispose, hint, initial (+11 more)

### Community 85 - "Windows Flutter Window"
Cohesion: 0.11
Nodes (6): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_, Win32Window::OnDestroy()

### Community 86 - "Auth VM"
Cohesion: 0.10
Nodes (16): dispose, email, fullName, _isLoggingOut, _isSignedIn, _isSubmitting, login, logout (+8 more)

### Community 87 - "Expense Categories VM"
Cohesion: 0.11
Nodes (19): AccountRepository, ExpenseRepository, accounts, companyId, _accounts, _expenses, load, save (+11 more)

### Community 88 - "Menu Page"
Cohesion: 0.07
Nodes (31): appbar, backgroundColor, BaseStatefulPage, BaseStatefulState, body, build, buildLoadingIndicator, floatingActionButton (+23 more)

### Community 89 - "Admin Users VM"
Cohesion: 0.10
Nodes (19): AccountStatus, AccountStatusLabel, _act, approve, countOf, disable, enable, filter (+11 more)

### Community 90 - "Expense Form Page"
Cohesion: 0.12
Nodes (17): appbar, body, createState, dispose, ExpenseFormPage, _ExpenseFormPageState, _formKey, _hasCamera (+9 more)

### Community 91 - "Team Models"
Cohesion: 0.11
Nodes (17): MemberRole, action, actorEmail, at, AuditLogModel, code, details, email (+9 more)

### Community 92 - "Ledger Page"
Cohesion: 0.13
Nodes (16): appbar, body, _compactRows, createState, _filters, initState, _ledger, LedgerPage (+8 more)

### Community 93 - "Company Model & Permissions"
Cohesion: 0.11
Nodes (17): assignable, can, canEditBooks, company, CompanyModel, currency, fiscalYearStartMonth, fromJson (+9 more)

### Community 94 - "team_repository.dart"
Cohesion: 0.11
Nodes (15): createInvite, getAuditLogs, getInvites, getMembers, _mapError, removeMember, _services, setRole (+7 more)

### Community 95 - "shop_services.dart"
Cohesion: 0.10
Nodes (15): acceptInvite, createCompany, getMyMembership, _services, acceptInvite, CompanyServices, createCompany, getMyMembership (+7 more)

### Community 96 - "Members Page"
Cohesion: 0.13
Nodes (17): appbar, body, _canManage, createState, floatingActionButton, initState, _invite, _MemberAction (+9 more)

### Community 97 - "Admin Account VM"
Cohesion: 0.11
Nodes (13): _account, backToAdminMenu, enterDashboard, _inDashboard, isAdmin, _isLoading, load, _loadFailed (+5 more)

### Community 98 - "Money Field"
Cohesion: 0.08
Nodes (17): applyDefault, AppSystemUi, darkBackground, lightBackground, autofocus, build, _controller, createState (+9 more)

### Community 99 - "CompanyViewModel"
Cohesion: 0.08
Nodes (30): body, build, CompanyGate, _CompanyGateState, _CompanyLoadPage, _CompanyLoadPageState, createState, initState (+22 more)

### Community 100 - "Journal VM Tests"
Cohesion: 0.11
Nodes (15): JournalEntryDraft, deleteDraft, entry, getEntries, lastDraft, lastPost, main, nextNo (+7 more)

### Community 101 - "package:provider/provider.dart"
Cohesion: 0.10
Nodes (8): build, child, appbar, body, createState, ReportsPage, _ReportsPageState, _spending

### Community 102 - "guided_entry_page.dart"
Cohesion: 0.13
Nodes (18): appbar, body, createState, dispose, _formKey, GuidedEntryPage, _GuidedEntryPageState, hint (+10 more)

### Community 103 - "Journal Entry Card"
Cohesion: 0.12
Nodes (15): _actions, _Amount, background, build, color, entry, EntryAction, isBusy (+7 more)

### Community 104 - "App Init & Supabase"
Cohesion: 0.08
Nodes (15): init, initialize, _logger, _supabaseKey, _supabaseUrl, callAPI, _client, _logger (+7 more)

### Community 105 - "Admin Models"
Cohesion: 0.12
Nodes (14): AccountModel, companyName, displayName, email, fromJson, fullName, isAdmin, json (+6 more)

### Community 106 - "Inventory Repository"
Cohesion: 0.12
Nodes (15): InventoryItemModel, StockMovementModel, getItems, getMovements, getRecipes, _mapError, paySupplier, Recipes (+7 more)

### Community 107 - "account_tile.dart"
Cohesion: 0.17
Nodes (9): account, AccountAction, AccountTile, background, build, color, label, onAction (+1 more)

### Community 108 - "Chart of Accounts Tests"
Cohesion: 0.07
Nodes (21): _data, _error, isComplete, isError, MyResponse, ResponseStatus, _status, cash (+13 more)

### Community 109 - "Pubspec Dependencies"
Cohesion: 0.11
Nodes (18): dependencies, cupertino_calendar_picker, cupertino_icons, flutter, flutter_localizations, flutter_screenutil_plus, image, image_picker (+10 more)

### Community 110 - "Auth Repository"
Cohesion: 0.13
Nodes (12): AuthRepository, email, isSignedIn, _mapAuthError, _services, signedInChanges, signIn, signInAnonymously (+4 more)

### Community 111 - "Report Repository"
Cohesion: 0.12
Nodes (12): TrialBalanceRow, FiscalYearModel, closeFiscalYear, getCashFlow, getFiscalYears, getLedger, getPeriodActivity, getTrialBalance (+4 more)

### Community 112 - "Sales Services"
Cohesion: 0.12
Nodes (15): _categories, _categoryColumns, getCategories, getProducts, getSales, _productColumns, _products, recordCardPayout (+7 more)

### Community 114 - "trial_balance_page.dart"
Cohesion: 0.08
Nodes (27): appbar, body, createState, _filters, initState, _modeLabel, open, _row (+19 more)

### Community 115 - "Products VM"
Cohesion: 0.14
Nodes (15): SalesRepository, companyId, load, _sales, saveCategory, saveProduct, _state, _updateState (+7 more)

### Community 116 - "Win32 Window API"
Cohesion: 0.19
Nodes (7): FlutterWindow::OnCreate(), Win32Window::Destroy(), Win32Window::OnCreate(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 117 - "Spend Widgets"
Cohesion: 0.09
Nodes (18): JournalEntryModel, build, entry, onTap, RecentEntryTile, build, category, CategoryBreakdown (+10 more)

### Community 118 - "Payment Method Model"
Cohesion: 0.15
Nodes (12): accountId, copyWith, fromJson, id, isActive, json, kind, name (+4 more)

### Community 120 - "app_date_picker.dart"
Cohesion: 0.20
Nodes (7): anchor, box, first, initial, last, picked, showAppDatePicker

### Community 121 - "BurgerBoss Plan: UI & RPCs"
Cohesion: 0.15
Nodes (10): Accounting entry expandable panel, BurgerBoss migration plan, account_ledger / trial_balance / close_fiscal_year RPCs, 8-character invite code, journal_entries.source_type / source_id, Migration C: roles and RLS role matrix, Milestones M1-M6, period_activity() RPC (+2 more)

### Community 122 - "Windows Runner Main"
Cohesion: 0.18
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 123 - "Sales Repository"
Cohesion: 0.14
Nodes (12): getCategories, getProducts, getSales, _mapError, recordCardPayout, recordSale, refundSale, salesReport (+4 more)

### Community 124 - "Expense Services"
Cohesion: 0.14
Nodes (13): _categories, _categoryColumns, createCategory, _expenses, getCategories, getExpenses, payExpense, receiptsBucket (+5 more)

### Community 126 - "Audit Log Page"
Cohesion: 0.19
Nodes (12): appbar, AuditLogPage, _AuditLogPageState, body, createState, _detail, _icon, initState (+4 more)

### Community 127 - "MVVM Pattern Doc"
Cohesion: 0.24
Nodes (9): BaseServices / callAPI, BaseStatefulPage, BaseViewModel, Dashboard feature (reference implementation), MyResponse result wrapper, providerAssets() / AppProviders, Repository layer, statusCodeOf / ErrorModel (+1 more)

### Community 128 - "Expense Repository"
Cohesion: 0.15
Nodes (10): ExpenseModel, getCategories, getExpenses, _mapError, payExpense, receiptUrl, recordExpense, saveCategory (+2 more)

### Community 129 - "BurgerBoss Plan: Ops Tables"
Cohesion: 0.23
Nodes (12): audit_logs, expense_categories / expenses, Migration B: operations core tables, receipts storage bucket, record_expense RPC, record_owner_transaction RPC, record_sale RPC, record_stock_adjustment RPC (+4 more)

### Community 131 - "Sales Report VM"
Cohesion: 0.15
Nodes (10): SalesReportModel, DateTimeParsing, companyId, isLoading, load, month, moveMonth, report (+2 more)

### Community 132 - "Inventory Services"
Cohesion: 0.15
Nodes (12): getItems, getMovements, getRecipes, _itemColumns, _items, paySupplier, recordCount, recordPurchase (+4 more)

### Community 133 - "buy_stock_page.dart"
Cohesion: 0.04
Nodes (42): build, createState, dispose, _query, _search, show, _templates, body (+34 more)

### Community 135 - "BurgerBoss Plan: Chart of Accounts"
Cohesion: 0.18
Nodes (11): account_subtype enum, account_templates library, Burger-shop starter chart of accounts, cash_flow_activity enum, cash_flow_statement RPC (direct method), Migration A: account classification, seed_default_accounts(), StatementSheet rows (lib/app/utils/statement_sheets.dart) (+3 more)

### Community 137 - "Native CMake Build"
Cohesion: 0.24
Nodes (12): APPLY_STANDARD_SETTINGS (Linux), Linux runner project (upsi_accounting binary), flutter_assemble target (Linux), flutter interface library (libflutter_linux_gtk), list_prepend, APPLY_STANDARD_SETTINGS (Windows), Windows upsi_accounting project, flutter_assemble target (Windows) (+4 more)

### Community 138 - "Shop Repository"
Cohesion: 0.20
Nodes (7): completeOnboarding, getPaymentMethods, json, _mapError, recordOwnerTransaction, _services, updatePaymentMethod

### Community 139 - "Web Manifest"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 142 - "Admin Repository"
Cohesion: 0.17
Nodes (9): AppUserModel, AdminRepository, getMyAccount, getUsers, _mapError, _services, setAdmin, setStatus (+1 more)

### Community 143 - "Expense Labels"
Cohesion: 0.33
Nodes (3): expenseIcons, iconData, label

### Community 144 - "Journal Services"
Cohesion: 0.20
Nodes (9): deleteDraft, _entries, getEntries, getEntry, JournalServices, postEntry, reverseEntry, saveEntry (+1 more)

### Community 145 - "Launcher Icons Config"
Cohesion: 0.20
Nodes (10): flutter_launcher_icons, adaptive_icon_background, adaptive_icon_foreground, android, image_path, ios, macos, remove_alpha_ios (+2 more)

### Community 147 - "Project Toolchain Rules"
Cohesion: 0.25
Nodes (6): graphify skill (/graphify trigger), gen-l10n en/ms localization, graphify knowledge graph usage rules, supabase/migrations applied in filename order, upsi_accounting project instructions, context.l10n / S.current strings

### Community 150 - "Pubspec Flutter Assets"
Cohesion: 0.25
Nodes (8): flutter, fonts, generate, uses-material-design, asset, family, fonts, weight

### Community 151 - "../../model/sales/sales_models.dart"
Cohesion: 0.29
Nodes (5): ProductCategoryModel, SaleStatus, label, ProductCategoryLabel, SaleStatusLabel

### Community 152 - "Pubspec Metadata"
Cohesion: 0.29
Nodes (6): description, environment, sdk, name, publish_to, version

### Community 153 - "BurgerBoss Plan: Screens"
Cohesion: 0.33
Nodes (6): Books (accountant tools area), Guided manual entries, Onboarding (replaces company setup), Sell (POS) screen, setup_opening_balances RPC, UI navigation tabs (Home/Sell/Spend/Stock/More)

### Community 154 - "Date Helpers"
Cohesion: 0.33
Nodes (5): dateOnly, Dates, fiscalYearStart, today, toJson

### Community 155 - "AppLocalizations Delegate"
Cohesion: 0.33
Nodes (5): AppLocalizations, _AppLocalizationsDelegate, AppLocalizationsEn, AppLocalizationsMs, of

### Community 156 - "Shop Labels"
Cohesion: 0.22
Nodes (6): EntrySource, PaymentKind, EntrySourceLabel, icon, label, PaymentKindLabel

### Community 157 - "App Config Flags"
Cohesion: 0.40
Nodes (3): AppConfig, skipLogin, stockEnabled

### Community 158 - "Web Icon Config"
Cohesion: 0.40
Nodes (5): web, background_color, generate, image_path, theme_color

### Community 159 - "Lint Options"
Cohesion: 0.50
Nodes (3): include, linter, rules

### Community 160 - "Dev Dependencies"
Cohesion: 0.50
Nodes (4): dev_dependencies, flutter_lints, flutter_test, sdk

### Community 161 - "Windows Icon Config"
Cohesion: 0.50
Nodes (4): windows, generate, icon_size, image_path

### Community 162 - ".Create"
Cohesion: 0.14
Nodes (8): Scale(), Point, x, y, Size, height, width, Win32Window::Win32Window()

### Community 169 - "owner_money_page.dart"
Cohesion: 0.13
Nodes (16): OwnerMoneyKind, appbar, body, createState, dispose, _formKey, initState, _note (+8 more)

## Knowledge Gaps
- **4460 isolated node(s):** `_MemberAction`, `_urgentErrorObservable`, `_canManage`, `createState`, `urgentError` (+4455 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 4886 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **25 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `CompanyViewModel` connect `CompanyViewModel` to `buy_stock_page.dart`, `Auth Pages & Gates`, `journal_page.dart`, `Company Setup Gate`, `expense_categories_page.dart`, `Sell & Checkout Pages`, `Spend & Expense Categories UI`, `Journal Form Page`, `Financial Statements Pages`, `owner_money_page.dart`, `Report Widgets`, `Stock Page`, `Company VM`, `State`, `../../../l10n/l10n.dart`, `Menu Page`, `Expense Form Page`, `Ledger Page`, `Members Page`, `package:provider/provider.dart`, `guided_entry_page.dart`, `trial_balance_page.dart`, `Audit Log Page`?**
  _High betweenness centrality (0.017) - this node is a cross-community bridge._
- **What connects `_MemberAction`, `_urgentErrorObservable`, `_canManage` to the rest of the system?**
  _4460 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `L10n Base Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002840909090909091 - nodes in this community are weakly interconnected._
- **Why does `Win32Window` connect `Win32 Window API` to `.Create`, `Windows Runner Headers`, `Win32 Window Impl`, `Win32 Message Types`, `Windows Flutter Window`?**
  _High betweenness centrality (0.015) - this node is a cross-community bridge._
- **Should `L10n English Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002894356005788712 - nodes in this community are weakly interconnected._
- **Why does `AppLocalizations` connect `AppLocalizations Delegate` to `Report PDF Export`, `Statement Sheets`, `L10n Base Strings`?**
  _High betweenness centrality (0.008) - this node is a cross-community bridge._
- **Should `L10n Malay Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002890173410404624 - nodes in this community are weakly interconnected._