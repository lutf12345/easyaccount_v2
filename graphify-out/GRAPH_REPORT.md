# Graph Report - eazy-accounting  (2026-12-16)

## Corpus Check
- 286 files · ~168,599 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 69 file(s) not represented in the graph (top: (none) 10, .xml 9, .ttf 9)

## Summary
- 6470 nodes · 9384 edges · 198 communities (169 shown, 29 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 48 edges (avg confidence: 0.89)
- Token cost: 165,469 input · 0 output

## Graph Freshness
- Built from commit: `47e304e0`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Localization Base Strings
- Malay Localization Strings
- English Localization Strings
- Design Constants and Colors
- Responsive Sizing Scale
- Login and Registration Pages
- Financial Statement Models
- Custom Text Form Field
- Report Models
- Formatting Utilities
- package:flutter/material.dart
- POS Selling and Checkout
- Financial Statements and Worksheet Pages
- Sales Models
- Journal Entry Pages
- Company Gate and Stock Pages
- Journal Entry Model
- Sales Tests
- Journal Entry Form ViewModel
- Report Widgets and Form Fields
- Inventory Tests
- package:provider/provider.dart
- Team Tests
- Guided Entry and Reports Pages
- Journal Tests
- Responsive Layout and App Entry
- Guided Entry ViewModel
- Report and Statement Tests
- Spending and Expense Categories
- Onboarding ViewModel
- Recipe and Stock Count ViewModels
- Expense and Shop Tests
- Account Model and Classification
- Apple Platform Runners
- Menus, Toggles and Chips
- onboarding_page.dart
- Expanded Button Widget
- Team Members and Audit Log
- Form Fields and Money Utils
- Alert Dialog Widget
- Dashboard ViewModel
- Inventory Models
- Buy Stock ViewModel
- Expense Form ViewModel
- Stock ViewModel
- Expense Models
- Expenses ViewModel
- Year End Closing ViewModel
- Shop Tests
- Linux Runner
- Report PDF Export
- Owner Money ViewModel
- User Dashboard Page
- Searchable Select Widget
- POS State
- Windows Build Workflow
- auth.users
- Admin Tests
- account_form_dialog.dart
- Journal Repository and Labels
- Period and Closing Tests
- Home Shell and Dashboard Tests
- Company ViewModel
- Journal ViewModel
- Period Report ViewModel
- App Init and Supabase Setup
- Chart of Accounts Tests
- Audit Log and Error Handling
- Auth and Company Tests
- Statement Sheets
- Stock Page
- Chart of Accounts ViewModel
- Ledger ViewModel
- Admin Users Page
- summary_card.dart
- Expense Categories ViewModel
- Money Field and System UI
- Spend and Recent Entry Widgets
- Sales Report Page and Routing
- Trial Balance ViewModel
- Field Label and Theme
- Journal Line Row
- BurgerBoss Migration Plan
- public
- account_services.dart
- Stateful Widgets and Gates
- Payment Methods ViewModel
- Phase 2 Sales Design
- MyResponse and Service Pattern
- Error Model and Status Codes
- Win32 Window Implementation
- Inventory Widgets and Units
- Windows Flutter Window
- Auth ViewModel
- Account Classification and Navigation Plan
- Menu Page and Products
- Admin Users ViewModel
- Expense Form Page
- Members Page
- CI Workflow
- public.journal_entries
- Ledger Page
- Account Status ViewModel
- package:supabase_flutter/supabase_flutter.dart
- Company and Membership Models
- Team Roles and Models
- Shop Repository and Services
- 20261208000000_inventory.sql
- buy_stock_page.dart
- App Dependencies
- Home Shell Navigation
- Journal Entry Card
- Inventory Repository
- Products ViewModel
- Admin Models
- Report Repository
- Sales Services
- trial_balance_page.dart
- 20261209000000_roles_and_audit.sql
- Win32 Window Class
- Phase 3 Inventory Design
- Payment Method Model
- Auth Repository
- Project Setup and Conventions
- Windows Runner Entry Point
- Sales Report ViewModel
- Sales Repository
- Expense Services
- public.companies
- MyResponse Class
- BaseViewModel
- Expense Repository
- Development Roadmap and Permissions
- Inventory Services
- DateTime
- Admin Repository
- Web App Manifest
- Journal Services
- Launcher Icon Config
- Win32 Message Handling
- 20261207000000_sales.sql
- Windows Plugin Registration
- Windows CMake Build
- Page Route Transitions
- Report Services
- Team Services
- journal_entry_form_state.dart
- Pubspec Flutter Assets
- Pubspec Metadata
- Date Helpers
- Expense Labels and Icons
- Localization Delegate Classes
- App Config Flags
- Linux CMake Build
- Web Icon Config
- Lint Rules
- Account Labels
- Dev Dependencies
- Windows Icon Config
- Win32 Point Struct
- Win32 Size Struct
- Android Main Activity
- Onboarding (replaces company setup)
- journal_view_models_test.dart
- build_info_checker.dart
- app_menu.dart
- ProductCategoryModel
- SaleStatus
- ReportPdf
- 20261206000000_expenses.sql
- admin_access/run.sh
- receipts_permission/run.sh
- EazyAccounting web entry (index.html)
- iOS Launch Screen Assets
- base_services.dart
- StatelessWidget
- money.dart
- report_pdf_test.dart
- public.accounts
- package:intl/intl.dart
- BaseServices
- AccountRepository
- MovementKind

## God Nodes (most connected - your core abstractions)
1. `CompanyViewModel` - 93 edges
2. `public.journal_entries` - 41 edges
3. `public.accounts` - 39 edges
4. `BaseStatefulPage` - 39 edges
5. `BaseStatefulState` - 39 edges
6. `public.companies` - 35 edges
7. `AuthViewModel` - 34 edges
8. `BaseViewModel` - 31 edges
9. `ErrorModel` - 31 edges
10. `public.journal_lines` - 29 edges

## Surprising Connections (you probably didn't know these)
- `Dashboard feature (reference implementation)` --conceptually_related_to--> `DashboardViewModel`  [INFERRED]
  docs/viewmodel_provider_pattern.md → lib/app/viewmodel/dashboard/dashboard_view_model.dart
- `BaseServices / callAPI` --references--> `BaseServices`  [EXTRACTED]
  docs/viewmodel_provider_pattern.md → lib/app/service/base_services.dart
- `public.can(company, action) permission matrix / MemberRole.can` --references--> `MemberRole`  [EXTRACTED]
  docs/burgerboss_plan.md → lib/app/model/company/company_model.dart
- `UI navigation tabs (Home/Sell/Spend/Stock/More)` --references--> `HomeShell`  [EXTRACTED]
  docs/burgerboss_plan.md → lib/app/view/home/home_shell.dart
- `public.can(company, action) permission matrix / MemberRole.can` --references--> `Permission`  [EXTRACTED]
  docs/burgerboss_plan.md → lib/app/model/company/company_model.dart

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **BurgerBoss RPCs that post journal entries** — docs_burgerboss_plan_record_sale, docs_burgerboss_plan_void_sale, docs_burgerboss_plan_record_expense, docs_burgerboss_plan_record_stock_purchase, docs_burgerboss_plan_record_stock_adjustment, docs_burgerboss_plan_record_owner_transaction, docs_burgerboss_plan_setup_opening_balances, docs_burgerboss_plan_journal_single_source_of_truth [EXTRACTED 1.00]
- **MVVM layer flow (View, ViewModel, Repository, Services, MyResponse)** — docs_viewmodel_provider_pattern_base_stateful_page, docs_viewmodel_provider_pattern_base_view_model, docs_viewmodel_provider_pattern_repository_layer, docs_viewmodel_provider_pattern_base_services, docs_viewmodel_provider_pattern_my_response [EXTRACTED 1.00]
- **Archived sale flow: plan consumption, post COGS, apply stock** — docs_eazy_accounting_archive_superpowers_plans_2026_12_13_phase_2_sales_service, docs_eazy_accounting_archive_superpowers_plans_2026_12_13_phase_3_inventory_service, docs_eazy_accounting_archive_superpowers_plans_2026_12_13_phase_3_plan_consumption, docs_eazy_accounting_archive_superpowers_plans_2026_12_13_phase_3_stock_level [INFERRED 0.95]

## Communities (198 total, 29 thin omitted)

### Community 0 - "Localization Base Strings"
Cohesion: 0.00
Nodes (698): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+690 more)

### Community 1 - "Malay Localization Strings"
Cohesion: 0.00
Nodes (690): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+682 more)

### Community 2 - "English Localization Strings"
Cohesion: 0.00
Nodes (690): abnormalBalanceHint, accountCodeLabel, accountCount, accountDeleted, accountDisabledMessage, accountDisabledReason, accountDisabledTitle, accountGroupLabel (+682 more)

### Community 3 - "Design Constants and Colors"
Cohesion: 0.01
Nodes (144): actionButtonBg, actionCriticalDefault, actionCriticalDisabled, actionCriticalHovered, actionCriticalPressed, actionPrimaryDefault, actionPrimaryDisabled, actionPrimaryHovered (+136 more)

### Community 4 - "Responsive Sizing Scale"
Cohesion: 0.02
Nodes (92): AppSizer, none, sp1, sp10, sp100, sp105, sp11, sp110 (+84 more)

### Community 5 - "Login and Registration Pages"
Cohesion: 0.04
Nodes (52): listUsers, myAccount, setAdmin, setStatus, AuthGate, _AuthGateState, _AutoSignInPage, build (+44 more)

### Community 6 - "Financial Statement Models"
Cohesion: 0.03
Nodes (71): accountId, activity, adjusted, adjustment, amount, asOf, balances, capitalBeforeProfit (+63 more)

### Community 7 - "Custom Text Form Field"
Cohesion: 0.03
Nodes (56): CustomTextFormFieldTheme, autoCorrect, autofillHints, autofocus, autoFormatLeadingDecimal, autoValidateMode, _border, build (+48 more)

### Community 8 - "Report Models"
Cohesion: 0.03
Nodes (60): accountId, _activity, amount, asOf, assets, balance, broughtDown, cashIn (+52 more)

### Community 9 - "Formatting Utilities"
Cohesion: 0.04
Nodes (57): Conversion, copyToClipboard, CustomTextInputFormatter, decimalPlace, DynamicParsing, EmailValidator, formatBytesInBinary, formatBytesInDecimal (+49 more)

### Community 10 - "package:flutter/material.dart"
Cohesion: 0.04
Nodes (41): AppShadTheme, theme, account, AccountAction, AccountTile, background, build, color (+33 more)

### Community 11 - "POS Selling and Checkout"
Cohesion: 0.06
Nodes (38): appbar, body, CheckoutPage, _CheckoutPageState, _complete, createState, open, _paymentsVersion (+30 more)

### Community 12 - "Financial Statements and Worksheet Pages"
Cohesion: 0.06
Nodes (32): appbar, body, createState, dispose, FinancialStatementsPage, _FinancialStatementsPageState, initialTab, initState (+24 more)

### Community 13 - "Sales Models"
Cohesion: 0.04
Nodes (46): accountId, amount, average, CartLine, categoryId, count, date, discount (+38 more)

### Community 14 - "Journal Entry Pages"
Cohesion: 0.05
Nodes (42): appbar, body, _bottomBar, _confirmPost, createState, _description, _descriptionFocus, dispose (+34 more)

### Community 15 - "Company Gate and Stock Pages"
Cohesion: 0.06
Nodes (41): body, build, CompanyGate, _CompanyGateState, _CompanyLoadPage, _CompanyLoadPageState, createState, initState (+33 more)

### Community 16 - "Journal Entry Model"
Cohesion: 0.04
Nodes (41): accountCode, accountId, accountName, canReverse, copyWith, credit, date, debit (+33 more)

### Community 17 - "Sales Tests"
Cohesion: 0.05
Nodes (35): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+27 more)

### Community 18 - "Journal Entry Form ViewModel"
Cohesion: 0.09
Nodes (20): addLine, companyId, _accounts, _existingId, isEdit, _journal, loadAccounts, _nextKey (+12 more)

### Community 19 - "Report Widgets and Form Fields"
Cohesion: 0.07
Nodes (29): alignEnd, amount, asOf, bold, build, color, doubleRule, failText (+21 more)

### Community 20 - "Inventory Tests"
Cohesion: 0.05
Nodes (31): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+23 more)

### Community 21 - "package:provider/provider.dart"
Cohesion: 0.05
Nodes (28): AdminHomePage, badge, build, _ChoiceCard, hint, icon, onTap, _openUsers (+20 more)

### Community 22 - "Team Tests"
Cohesion: 0.05
Nodes (26): main, c, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget (+18 more)

### Community 23 - "Guided Entry and Reports Pages"
Cohesion: 0.06
Nodes (41): BaseStatefulPage, BaseStatefulState, BooksPage, _BooksPageState, appbar, body, createState, dispose (+33 more)

### Community 24 - "Journal Tests"
Cohesion: 0.06
Nodes (20): _amount, company, ensureVisible, enterText, field, load, main, _pickAccount (+12 more)

### Community 25 - "Responsive Layout and App Entry"
Cohesion: 0.04
Nodes (30): build, child, designSize, expanded, fontSizeResolver, fromWidth, isCompact, isExpanded (+22 more)

### Community 26 - "Guided Entry ViewModel"
Cohesion: 0.05
Nodes (36): GuidedTemplateLabel, _account, _accounts, amount, canSave, _cash, companyId, creditAllowed (+28 more)

### Community 27 - "Report and Statement Tests"
Cohesion: 0.04
Nodes (31): textFieldTitled, main, adjustedRows, main, tb, unadjustedRows, yearEnd, company (+23 more)

### Community 28 - "Spending and Expense Categories"
Cohesion: 0.07
Nodes (32): appbar, body, _canEdit, createState, _edit, ExpenseCategoriesPage, _ExpenseCategoriesPageState, floatingActionButton (+24 more)

### Community 29 - "Onboarding ViewModel"
Cohesion: 0.08
Nodes (35): accountIds, amountOf, amounts, capital, copyWith, fields, isLoading, isSaving (+27 more)

### Community 30 - "Recipe and Stock Count ViewModels"
Cohesion: 0.09
Nodes (21): ProductModel, InventoryRepository, add, companyId, cost, costOf, _inventory, isLoading (+13 more)

### Community 31 - "Expense and Shop Tests"
Cohesion: 0.06
Nodes (27): company, ensureVisible, load, main, _pump, pumpAndSettle, pumpWidget, tap (+19 more)

### Community 32 - "Account Model and Classification"
Cohesion: 0.05
Nodes (35): AccountDraft, AccountModel, AccountSubtype, AccountType, activity, BalanceSide, CashFlowActivity, code (+27 more)

### Community 33 - "Apple Platform Runners"
Cohesion: 0.06
Nodes (17): app_links, Cocoa, file_selector_macos, Flutter, FlutterMacOS, Foundation, AppDelegate, RunnerTests (+9 more)

### Community 34 - "Menus, Toggles and Chips"
Cohesion: 0.10
Nodes (16): AppChoiceChip, avatar, build, label, onSelected, selected, AppCheckboxTile, AppSwitch (+8 more)

### Community 35 - "onboarding_page.dart"
Cohesion: 0.08
Nodes (25): _amounts, appbar, body, build, createState, _fieldLabel, initState, OnboardingPage (+17 more)

### Community 36 - "Expanded Button Widget"
Cohesion: 0.06
Nodes (30): ExpandedButtonTheme, backgroundColor, borderColor, build, _controller, createState, disable, dispose (+22 more)

### Community 37 - "Team Members and Audit Log"
Cohesion: 0.07
Nodes (27): createInvite, getAuditLogs, getInvites, getMembers, _mapError, removeMember, _services, setRole (+19 more)

### Community 38 - "Form Fields and Money Utils"
Cohesion: 0.09
Nodes (20): accountCode, appFieldTextStyle, appInputDecoration, build, child, chipLabelStyle, code, _email (+12 more)

### Community 39 - "Alert Dialog Widget"
Cohesion: 0.06
Nodes (30): actions, build, _buildActions, _buildBody, _buildHeader, cancelButtonText, cancelButtonTheme, _canConfirm (+22 more)

### Community 40 - "Dashboard ViewModel"
Cohesion: 0.10
Nodes (31): assets, cashAccounts, cashTotal, copyWith, DashboardState, equationHolds, equity, expenses (+23 more)

### Community 41 - "Inventory Models"
Cohesion: 0.06
Nodes (29): accountId, avgUnitCost, copyWith, count, date, format, fromJson, id (+21 more)

### Community 42 - "Buy Stock ViewModel"
Cohesion: 0.09
Nodes (30): _account, BuyStockState, canSave, cashAccounts, copyWith, date, isLoading, isSaving (+22 more)

### Community 43 - "Expense Form ViewModel"
Cohesion: 0.09
Nodes (30): _account, amount, canSave, cashAccounts, categories, category, categoryId, copyWith (+22 more)

### Community 44 - "Stock ViewModel"
Cohesion: 0.09
Nodes (30): accountByKey, active, cashAccounts, copyWith, inventoryAccounts, isLoading, isSaving, items (+22 more)

### Community 45 - "Expense Models"
Cohesion: 0.07
Nodes (26): accountId, amount, bytes, categoryId, contentType, date, extension, fromJson (+18 more)

### Community 46 - "Expenses ViewModel"
Cohesion: 0.09
Nodes (29): accountOf, cashAccounts, categories, categoryOf, CategoryTotal, copyWith, _counted, ExpensesState (+21 more)

### Community 47 - "Year End Closing ViewModel"
Cohesion: 0.09
Nodes (28): canClose, capitalAccountId, copyWith, equityAccounts, incomeSummaryAccountId, isClosing, isLoading, lastClosed (+20 more)

### Community 48 - "Shop Tests"
Cohesion: 0.05
Nodes (28): anchor, box, first, initial, last, picked, showAppDatePicker, c (+20 more)

### Community 49 - "Linux Runner"
Cohesion: 0.08
Nodes (13): fl_register_plugins(), main(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line(), my_application_new() (+5 more)

### Community 50 - "Report PDF Export"
Cohesion: 0.06
Nodes (27): _balance, _check, companyName, _date, _document, financialStatements, _grey, _highlight (+19 more)

### Community 51 - "Owner Money ViewModel"
Cohesion: 0.09
Nodes (28): amount, canSave, capitalName, cashAccount, cashAccountId, cashAccounts, copyWith, date (+20 more)

### Community 52 - "User Dashboard Page"
Cohesion: 0.05
Nodes (30): appbar, body, _buyStock, createState, initState, _monthCard, _ownerMoney, _recentList (+22 more)

### Community 53 - "Searchable Select Widget"
Cohesion: 0.07
Nodes (24): AppSelect, _AppSelectState, build, computeMaxIntrinsicHeight, computeMaxIntrinsicWidth, computeMinIntrinsicHeight, computeMinIntrinsicWidth, _controller (+16 more)

### Community 54 - "POS State"
Cohesion: 0.05
Nodes (56): accountByKey, accountOf, canCharge, cart, cashAccounts, cashPart, categories, categoryId (+48 more)

### Community 55 - "Windows Build Workflow"
Cohesion: 0.07
Nodes (28): runs-on, steps, timeout-minutes, concurrency, cancel-in-progress, group, SUPABASE_PUBLISHABLE_KEY, SUPABASE_URL (+20 more)

### Community 56 - "auth.users"
Cohesion: 0.11
Nodes (22): public.try_uuid(), admin_audit_logs_created_idx, on_auth_user_created, on_auth_user_email_changed, profiles_status_idx, public.admin_audit_logs, public.admin_set_admin(), public.admin_set_status() (+14 more)

### Community 57 - "Admin Tests"
Cohesion: 0.08
Nodes (17): ensureVisible, main, _pump, pumpAndSettle, pumpWidget, tap, _tap, account (+9 more)

### Community 58 - "account_form_dialog.dart"
Cohesion: 0.04
Nodes (54): appbar, body, ChartOfAccountsPage, _ChartOfAccountsPageState, _confirmDelete, createState, dispose, floatingActionButton (+46 more)

### Community 59 - "Journal Repository and Labels"
Cohesion: 0.09
Nodes (21): EntryType, date, deleteDraft, description, getEntries, getEntry, id, JournalFilter (+13 more)

### Community 60 - "Period and Closing Tests"
Cohesion: 0.08
Nodes (15): company, load, main, _period, _pump, pumpAndSettle, pumpWidget, capital (+7 more)

### Community 61 - "Home Shell and Dashboard Tests"
Cohesion: 0.08
Nodes (14): company, journal, load, main, pumpAndSettle, _pumpAt, pumpWidget, sizes (+6 more)

### Community 62 - "Company ViewModel"
Cohesion: 0.11
Nodes (19): can, canEditBooks, company, CompanyState, copyWith, hasLoaded, isLoading, isSaving (+11 more)

### Community 63 - "Journal ViewModel"
Cohesion: 0.11
Nodes (23): busyEntryId, copyWith, entries, filter, hasLoaded, hasMore, isBusy, isLoading (+15 more)

### Community 64 - "Period Report ViewModel"
Cohesion: 0.10
Nodes (23): asOf, cashFlow, copyWith, isLoading, PeriodReportState, statements, worksheet, year (+15 more)

### Community 65 - "App Init and Supabase Setup"
Cohesion: 0.12
Nodes (8): init, initialize, _logger, _supabaseKey, _supabaseUrl, callAPI, _client, _logger

### Community 66 - "Chart of Accounts Tests"
Cohesion: 0.12
Nodes (9): company, companyRepo, load, main, _pump, pumpAndSettle, pumpWidget, role (+1 more)

### Community 67 - "Audit Log and Error Handling"
Cohesion: 0.09
Nodes (22): AccountTemplateModel, createAccount, deleteAccount, getAccounts, getTemplates, _mapError, _services, setActive (+14 more)

### Community 68 - "Auth and Company Tests"
Cohesion: 0.08
Nodes (22): CompanyRepository, anonymousCalls, anonymousResult, changes, createCompany, createResult, _dummy, FakeCompanyRepository (+14 more)

### Community 69 - "Statement Sheets"
Cohesion: 0.09
Nodes (24): bold, cashFlows, changesInEquity, doubleRule, financialPosition, indent, inner, l10n (+16 more)

### Community 70 - "Stock Page"
Cohesion: 0.12
Nodes (21): appbar, body, build, _buy, _can, _canEdit, _count, createState (+13 more)

### Community 71 - "Chart of Accounts ViewModel"
Cohesion: 0.11
Nodes (22): accounts, ChartOfAccountsState, copyWith, hasLoaded, isLoading, isSaving, query, showInactive (+14 more)

### Community 72 - "Ledger ViewModel"
Cohesion: 0.11
Nodes (22): accountId, copyWith, from, isLoading, ledger, LedgerState, _sentinel, tAccount (+14 more)

### Community 73 - "Admin Users Page"
Cohesion: 0.10
Nodes (23): _actionLabel, actions, _actionsFor, appbar, body, build, _confirm, createState (+15 more)

### Community 74 - "summary_card.dart"
Cohesion: 0.17
Nodes (9): accentColor, accentSurface, amount, build, footnote, highlighted, icon, label (+1 more)

### Community 75 - "Expense Categories ViewModel"
Cohesion: 0.16
Nodes (14): accountOf, categories, copyWith, ExpenseCategoriesState, isLoading, isSaving, accounts, companyId (+6 more)

### Community 76 - "Money Field and System UI"
Cohesion: 0.12
Nodes (15): autofocus, build, _controller, createState, dispose, enabled, hint, initialCents (+7 more)

### Community 77 - "Spend and Recent Entry Widgets"
Cohesion: 0.13
Nodes (13): build, category, CategoryBreakdown, expense, ExpenseTile, month, MonthSwitcher, onMove (+5 more)

### Community 78 - "Sales Report Page and Routing"
Cohesion: 0.08
Nodes (23): ErrorModel, appbar, body, createState, initState, open, _report, SalesReportPage (+15 more)

### Community 79 - "Trial Balance ViewModel"
Cohesion: 0.13
Nodes (19): asOf, copyWith, hideZero, includeAdjusting, includeClosing, isLoading, mode, model (+11 more)

### Community 80 - "Field Label and Theme"
Cohesion: 0.09
Nodes (13): AppTheme, defaultTheme, getDefaultInputBorder, getErrorInputBorder, build, fieldInfo, FieldLabel, FieldLabelNew (+5 more)

### Community 81 - "Journal Line Row"
Cohesion: 0.09
Nodes (22): JournalLineDraft, account, accounts, _amountField, build, compact, createState, _credit (+14 more)

### Community 82 - "BurgerBoss Migration Plan"
Cohesion: 0.09
Nodes (23): Accounting entry expandable panel, audit_logs, BurgerBoss migration plan, expense_categories / expenses, 8-character invite code, journal_entries.source_type / source_id, Migration B: operations core tables, Migration C: roles and RLS role matrix (+15 more)

### Community 83 - "public"
Cohesion: 0.16
Nodes (23): public.post_entry_internal(), public.close_fiscal_year(), public.post_closing_entry(), public.post_entry_internal(), payment_methods_company_idx, payment_methods_guard, payment_methods_set_updated_at, public.complete_onboarding() (+15 more)

### Community 84 - "account_services.dart"
Cohesion: 0.25
Nodes (7): AccountServices, createAccount, deleteAccount, getAccounts, getTemplates, _table, updateAccount

### Community 85 - "Stateful Widgets and Gates"
Cohesion: 0.14
Nodes (18): AccountFormDialog, _AccountFormDialogState, _DisableDialog, _DisableDialogState, AccountGate, _AccountGateState, _AccountPickerSheet, _AccountPickerSheetState (+10 more)

### Community 86 - "Payment Methods ViewModel"
Cohesion: 0.15
Nodes (15): copyWith, isLoading, methods, PaymentMethodsState, savingId, accounts, companyId, _accounts (+7 more)

### Community 87 - "Phase 2 Sales Design"
Cohesion: 0.18
Nodes (12): Cash rounding to 5 sen, Default restaurant chart of accounts, complete_sale RPC, ApprovalService.authorise, ExpenseService (submit, approve, reject, reverse), Phase 2 implementation plan: products, POS, sales, expenses, ProductRepository (archived), Sale calculator (allocate / calculateSale) (+4 more)

### Community 88 - "MyResponse and Service Pattern"
Cohesion: 0.10
Nodes (18): BaseServices / callAPI, MyResponse result wrapper, Repository layer, MyResponse, cash, createAccount, deleteAccount, deleteResult (+10 more)

### Community 89 - "Error Model and Status Codes"
Cohesion: 0.10
Nodes (19): code, errorMessage, errorMessageOf, forbidden, hashCode, HttpErrorCode, isUrgent, none (+11 more)

### Community 90 - "Win32 Window Implementation"
Cohesion: 0.13
Nodes (7): Win32Window::Destroy(), EnableNonClientDpiScaling, Scale(), Win32Window::Win32Window(), WindowClassRegistrar, class_registered_, instance_

### Community 91 - "Inventory Widgets and Units"
Cohesion: 0.10
Nodes (20): StockUnit, build, _c, createState, dispose, hint, initial, isRequired (+12 more)

### Community 92 - "Windows Flutter Window"
Cohesion: 0.11
Nodes (6): FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_, Win32Window::OnDestroy()

### Community 93 - "Auth ViewModel"
Cohesion: 0.10
Nodes (16): dispose, email, fullName, _isLoggingOut, _isSignedIn, _isSubmitting, login, logout (+8 more)

### Community 94 - "Account Classification and Navigation Plan"
Cohesion: 0.13
Nodes (16): account_subtype enum, account_templates library, Books (accountant tools area), Burger-shop starter chart of accounts, Card payout (clears Card Settlement Receivable), cash_flow_activity enum, cash_flow_statement RPC (direct method), account_ledger / trial_balance / close_fiscal_year RPCs (+8 more)

### Community 95 - "Menu Page and Products"
Cohesion: 0.13
Nodes (15): appbar, body, _canEdit, closed, createState, _editCategory, _editProduct, floatingActionButton (+7 more)

### Community 96 - "Admin Users ViewModel"
Cohesion: 0.11
Nodes (17): _act, approve, countOf, disable, enable, filter, isLoading, isSaving (+9 more)

### Community 97 - "Expense Form Page"
Cohesion: 0.13
Nodes (17): appbar, body, createState, dispose, ExpenseFormPage, _ExpenseFormPageState, _formKey, _hasCamera (+9 more)

### Community 98 - "Members Page"
Cohesion: 0.13
Nodes (17): appbar, body, _canManage, createState, floatingActionButton, initState, _invite, _MemberAction (+9 more)

### Community 99 - "CI Workflow"
Cohesion: 0.11
Nodes (18): name, runs-on, steps, jobs, flutter, name, on, pull_request (+10 more)

### Community 100 - "public.journal_entries"
Cohesion: 0.14
Nodes (25): companies_lock_fiscal_start, journal_entries_company_date_idx, journal_entries_guard, journal_entries_one_reversal, journal_entries_set_updated_at, journal_lines_account_idx, journal_lines_guard, public.companies_lock_fiscal_start() (+17 more)

### Community 101 - "Ledger Page"
Cohesion: 0.13
Nodes (16): appbar, body, _compactRows, createState, _filters, initState, _ledger, LedgerPage (+8 more)

### Community 102 - "Account Status ViewModel"
Cohesion: 0.11
Nodes (13): _account, backToAdminMenu, enterDashboard, _inDashboard, isAdmin, _isLoading, load, _loadFailed (+5 more)

### Community 103 - "package:supabase_flutter/supabase_flutter.dart"
Cohesion: 0.13
Nodes (11): acceptInvite, createCompany, getMyMembership, _services, AuthServices, authStateChanges, signIn, signInAnonymously (+3 more)

### Community 104 - "Company and Membership Models"
Cohesion: 0.11
Nodes (16): assignable, can, canEditBooks, company, CompanyModel, currency, fiscalYearStartMonth, fromJson (+8 more)

### Community 105 - "Team Roles and Models"
Cohesion: 0.11
Nodes (17): MemberRole, action, actorEmail, at, AuditLogModel, code, details, email (+9 more)

### Community 106 - "Shop Repository and Services"
Cohesion: 0.15
Nodes (10): completeOnboarding, getPaymentMethods, json, _mapError, OwnerMoneyKind, recordOwnerTransaction, _services, ShopRepository (+2 more)

### Community 107 - "20261208000000_inventory.sql"
Cohesion: 0.16
Nodes (23): public.products, inventory_items_guard, inventory_items_set_updated_at, public.inventory_items, public.inventory_items_guard(), public.recipes, public.record_stock_count(), public.record_stock_purchase() (+15 more)

### Community 108 - "buy_stock_page.dart"
Cohesion: 0.06
Nodes (30): App, build, home, appbar, body, BuyStockPage, _BuyStockPageState, createState (+22 more)

### Community 109 - "App Dependencies"
Cohesion: 0.11
Nodes (18): dependencies, cupertino_calendar_picker, cupertino_icons, flutter, flutter_localizations, flutter_screenutil_plus, image, image_picker (+10 more)

### Community 110 - "Home Shell Navigation"
Cohesion: 0.12
Nodes (10): build, createState, HomeShell, _HomeShellState, _index, _page, _roleTabs, _Tab (+2 more)

### Community 111 - "Journal Entry Card"
Cohesion: 0.12
Nodes (15): _actions, _Amount, background, build, color, entry, EntryAction, isBusy (+7 more)

### Community 112 - "Inventory Repository"
Cohesion: 0.12
Nodes (15): InventoryItemModel, StockMovementModel, getItems, getMovements, getRecipes, _mapError, paySupplier, Recipes (+7 more)

### Community 113 - "Products ViewModel"
Cohesion: 0.17
Nodes (13): categories, copyWith, isLoading, products, productsIn, ProductsState, companyId, load (+5 more)

### Community 114 - "Admin Models"
Cohesion: 0.11
Nodes (16): AccountModel, AccountStatus, companyName, displayName, email, fromJson, fullName, isAdmin (+8 more)

### Community 115 - "Report Repository"
Cohesion: 0.12
Nodes (12): TrialBalanceRow, FiscalYearModel, closeFiscalYear, getCashFlow, getFiscalYears, getLedger, getPeriodActivity, getTrialBalance (+4 more)

### Community 116 - "Sales Services"
Cohesion: 0.12
Nodes (15): _categories, _categoryColumns, getCategories, getProducts, getSales, _productColumns, _products, recordCardPayout (+7 more)

### Community 117 - "trial_balance_page.dart"
Cohesion: 0.07
Nodes (20): appbar, body, createState, ReportsPage, _ReportsPageState, _spending, appbar, body (+12 more)

### Community 118 - "20261209000000_roles_and_audit.sql"
Cohesion: 0.10
Nodes (22): audit_accounts, audit_fiscal_years, audit_journal, audit_logs_company_idx, audit_members, audit_payment_methods, audit_products, audit_sales (+14 more)

### Community 119 - "Win32 Window Class"
Cohesion: 0.15
Nodes (8): FlutterWindow::OnCreate(), Win32Window::GetClientArea(), Win32Window::OnCreate(), Win32Window::Show(), Win32Window, child_content_, quit_on_close_, window_handle_

### Community 120 - "Phase 3 Inventory Design"
Cohesion: 0.14
Nodes (14): record_stock_adjustment RPC, record_stock_purchase RPC, stock_movements (append-only), Manager approval PIN for void/refund, refund_sale RPC, void_sale RPC (archived plan), Phase 3 implementation plan: inventory, recipes, stock costing, InventoryService (opening, stock in, count, waste) (+6 more)

### Community 121 - "Payment Method Model"
Cohesion: 0.13
Nodes (14): accountId, copyWith, fromJson, id, isActive, json, kind, name (+6 more)

### Community 122 - "Auth Repository"
Cohesion: 0.13
Nodes (12): AuthRepository, email, isSignedIn, _mapAuthError, _services, signedInChanges, signIn, signInAnonymously (+4 more)

### Community 123 - "Project Setup and Conventions"
Cohesion: 0.12
Nodes (19): graphify skill (/graphify trigger), fvm-pinned Flutter SDK 3.41.0, gen-l10n en/ms localization, graphify knowledge graph usage rules, config/supabase.json dart-define (publishable key only), supabase/migrations applied in filename order, upsi_accounting project instructions, archive/eazy-accounting-original branch and backup (+11 more)

### Community 124 - "Windows Runner Entry Point"
Cohesion: 0.18
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 125 - "Sales Report ViewModel"
Cohesion: 0.15
Nodes (9): SalesReportModel, companyId, isLoading, load, month, moveMonth, report, _sales (+1 more)

### Community 126 - "Sales Repository"
Cohesion: 0.12
Nodes (14): getCategories, getProducts, getSales, _mapError, recordCardPayout, recordSale, refundSale, salesReport (+6 more)

### Community 127 - "Expense Services"
Cohesion: 0.13
Nodes (13): _categories, _categoryColumns, createCategory, _expenses, getCategories, getExpenses, payExpense, receiptsBucket (+5 more)

### Community 128 - "public.companies"
Cohesion: 0.15
Nodes (23): accounts_company_type_idx, accounts_keep_company, accounts_set_updated_at, companies_set_updated_at, company_members_one_company_per_user, public.accounts_keep_company(), public.companies, public.company_members (+15 more)

### Community 129 - "MyResponse Class"
Cohesion: 0.15
Nodes (6): _data, _error, isComplete, isError, ResponseStatus, _status

### Community 130 - "BaseViewModel"
Cohesion: 0.40
Nodes (5): BaseStatefulPage, BaseViewModel, Session expiry handling (urgentError 401/403), statusCodeOf / ErrorModel, statusCodeOf

### Community 131 - "Expense Repository"
Cohesion: 0.14
Nodes (12): ExpenseModel, ExpenseRepository, getCategories, getExpenses, _mapError, payExpense, receiptUrl, recordExpense (+4 more)

### Community 132 - "Development Roadmap and Permissions"
Cohesion: 0.16
Nodes (10): public.can(company, action) permission matrix / MemberRole.can, AI business assistant (Edge Function), eazyAccounting Development Plan (archived), Financial reports and statements, Employees and payroll (out of scope), Phased roadmap (Phases 0-7), Configurable roles and permissions (has_permission), shop_registrations / platform_admins approval (+2 more)

### Community 133 - "Inventory Services"
Cohesion: 0.15
Nodes (12): getItems, getMovements, getRecipes, _itemColumns, _items, paySupplier, recordCount, recordPurchase (+4 more)

### Community 134 - "DateTime"
Cohesion: 0.11
Nodes (14): DateTimeParsing, companyId, counted, difference, differenceValue, _inventory, isLoading, isSaving (+6 more)

### Community 135 - "Admin Repository"
Cohesion: 0.17
Nodes (9): AppUserModel, AdminRepository, getMyAccount, getUsers, _mapError, _services, setAdmin, setStatus (+1 more)

### Community 136 - "Web App Manifest"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 138 - "Journal Services"
Cohesion: 0.22
Nodes (8): deleteDraft, _entries, getEntries, getEntry, postEntry, reverseEntry, saveEntry, _select

### Community 139 - "Launcher Icon Config"
Cohesion: 0.20
Nodes (10): flutter_launcher_icons, adaptive_icon_background, adaptive_icon_foreground, android, image_path, ios, macos, remove_alpha_ios (+2 more)

### Community 141 - "20261207000000_sales.sql"
Cohesion: 0.17
Nodes (20): product_categories_guard, products_company_idx, products_keep_company, products_set_updated_at, public.product_categories, public.product_categories_guard(), public.products_keep_company(), public.record_sale() (+12 more)

### Community 143 - "Windows CMake Build"
Cohesion: 0.39
Nodes (7): APPLY_STANDARD_SETTINGS (Windows), Windows upsi_accounting project, flutter_assemble target (Windows), flutter interface library (flutter_windows.dll), flutter_wrapper_app, flutter_wrapper_plugin, Windows runner executable

### Community 144 - "Page Route Transitions"
Cohesion: 0.25
Nodes (3): CustomPageRouteTwo, customTransitionDuration, transitionDuration

### Community 145 - "Report Services"
Cohesion: 0.25
Nodes (7): closeFiscalYear, getCashFlow, getFiscalYears, getLedger, getPeriodActivity, getTrialBalance, ReportServices

### Community 146 - "Team Services"
Cohesion: 0.25
Nodes (7): createInvite, getAuditLogs, getInvites, getMembers, removeMember, setRole, TeamServices

### Community 147 - "journal_entry_form_state.dart"
Cohesion: 0.10
Nodes (20): accountById, activeAccounts, canPost, canSaveDraft, copyWith, date, description, difference (+12 more)

### Community 148 - "Pubspec Flutter Assets"
Cohesion: 0.25
Nodes (8): flutter, fonts, generate, uses-material-design, asset, family, fonts, weight

### Community 149 - "Pubspec Metadata"
Cohesion: 0.29
Nodes (6): description, environment, sdk, name, publish_to, version

### Community 150 - "Date Helpers"
Cohesion: 0.33
Nodes (5): dateOnly, Dates, fiscalYearStart, today, toJson

### Community 151 - "Expense Labels and Icons"
Cohesion: 0.20
Nodes (7): ExpenseCategoryModel, ExpenseStatus, ExpenseCategoryLabel, expenseIcons, ExpenseStatusLabel, iconData, label

### Community 152 - "Localization Delegate Classes"
Cohesion: 0.33
Nodes (5): AppLocalizations, _AppLocalizationsDelegate, AppLocalizationsEn, AppLocalizationsMs, of

### Community 153 - "App Config Flags"
Cohesion: 0.40
Nodes (3): AppConfig, skipLogin, stockEnabled

### Community 154 - "Linux CMake Build"
Cohesion: 0.50
Nodes (5): APPLY_STANDARD_SETTINGS (Linux), Linux runner project (upsi_accounting binary), flutter_assemble target (Linux), flutter interface library (libflutter_linux_gtk), list_prepend

### Community 155 - "Web Icon Config"
Cohesion: 0.40
Nodes (5): web, background_color, generate, image_path, theme_color

### Community 156 - "Lint Rules"
Cohesion: 0.50
Nodes (3): include, linter, rules

### Community 158 - "Dev Dependencies"
Cohesion: 0.50
Nodes (4): dev_dependencies, flutter_lints, flutter_test, sdk

### Community 159 - "Windows Icon Config"
Cohesion: 0.50
Nodes (4): windows, generate, icon_size, image_path

### Community 160 - "Win32 Point Struct"
Cohesion: 0.50
Nodes (3): Point, x, y

### Community 161 - "Win32 Size Struct"
Cohesion: 0.50
Nodes (3): Size, height, width

### Community 165 - "journal_view_models_test.dart"
Cohesion: 0.11
Nodes (15): JournalEntryDraft, deleteDraft, entry, getEntries, lastDraft, lastPost, main, nextNo (+7 more)

### Community 166 - "build_info_checker.dart"
Cohesion: 0.12
Nodes (11): BuildInfoChecker, getBuildInfo, getNavigationInfo, isButtonNavigationEnabled, _logger, printBuildInfo, printNavigationInfo, applyDefault (+3 more)

### Community 167 - "app_menu.dart"
Cohesion: 0.12
Nodes (15): alignEnd, AppMenuItem, build, child, _controller, createState, destructive, dispose (+7 more)

### Community 171 - "20261206000000_expenses.sql"
Cohesion: 0.24
Nodes (13): expense_categories_guard, expense_categories_key_idx, expense_categories_set_updated_at, expenses_company_date_idx, public.expense_categories, public.expense_categories_guard(), public.expenses, public.pay_expense() (+5 more)

### Community 185 - "base_services.dart"
Cohesion: 0.15
Nodes (10): acceptInvite, createCompany, getMyMembership, _membersTable, completeOnboarding, getPaymentMethods, _methods, recordOwnerTransaction (+2 more)

### Community 186 - "StatelessWidget"
Cohesion: 0.14
Nodes (13): _UserTile, HubList, StockPage, AmountCell, BalanceCheck, ColumnHeading, DateField, FiscalPeriodSelector (+5 more)

### Community 187 - "money.dart"
Cohesion: 0.17
Nodes (9): format, fromJson, _input, maxCents, Money, parse, parseSigned, toInput (+1 more)

### Community 189 - "public.accounts"
Cohesion: 0.27
Nodes (8): public.accounts, accounts_company_system_key_idx, accounts_guard_system, public.account_ledger(), public.account_templates, public.accounts_guard_system(), public.cash_flow_statement(), public.seed_default_accounts()

### Community 190 - "package:intl/intl.dart"
Cohesion: 0.22
Nodes (5): JournalEntryModel, build, entry, onTap, RecentEntryTile

### Community 191 - "BaseServices"
Cohesion: 0.33
Nodes (6): AdminServices, BaseServices, ExpenseServices, InventoryServices, JournalServices, SalesServices

### Community 192 - "AccountRepository"
Cohesion: 0.67
Nodes (3): AccountRepository, FakeAccountRepository, FakeEquityAccounts

## Knowledge Gaps
- **4455 isolated node(s):** `abnormalBalanceHint`, `accountCodeLabel`, `accountCount`, `accountDeleted`, `accountDisabledMessage` (+4450 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 4917 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **29 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `MemberRole` connect `Team Roles and Models` to `Members Page`, `Development Roadmap and Permissions`, `Company and Membership Models`, `Admin Models`, `Team Tests`?**
  _High betweenness centrality (0.018) - this node is a cross-community bridge._
- **What connects `abnormalBalanceHint`, `accountCodeLabel`, `accountCount` to the rest of the system?**
  _4455 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Localization Base Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002840909090909091 - nodes in this community are weakly interconnected._
- **Why does `public.can(company, action) permission matrix / MemberRole.can` connect `Development Roadmap and Permissions` to `Team Roles and Models`, `BurgerBoss Migration Plan`?**
  _High betweenness centrality (0.018) - this node is a cross-community bridge._
- **Should `Malay Localization Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002890173410404624 - nodes in this community are weakly interconnected._
- **Should `English Localization Strings` be split into smaller, more focused modules?**
  _Cohesion score 0.002894356005788712 - nodes in this community are weakly interconnected._
- **Should `Design Constants and Colors` be split into smaller, more focused modules?**
  _Cohesion score 0.013513513513513514 - nodes in this community are weakly interconnected._