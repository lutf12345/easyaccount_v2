import '../../../l10n/l10n.dart';
import '../../model/account/account_model.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/account_repository.dart';
import '../../repository/journal_repository.dart';
import '../../utils/dates.dart';
import '../base_view_model.dart';
import '../shop/owner_money_view_model.dart' show EntryPreviewLine;

/// Common transactions with the debit and credit already decided: the user
/// picks the accounts from short, relevant lists and types the amount.
enum GuidedTemplate {
  /// Dr non-current asset / Cr cash or bank.
  buyEquipment,

  /// Dr cash or bank / Cr loan.
  takeLoan,

  /// Dr loan (+ Dr Interest Expense) / Cr cash or bank.
  repayLoan,

  /// Dr Depreciation Expense / Cr Accumulated Depreciation (adjusting).
  depreciation,

  /// Dr Prepaid … / Cr cash or bank.
  prepay,

  /// Dr expense / Cr Prepaid … (adjusting).
  usePrepaid;

  EntryType get entryType => this == depreciation || this == usePrepaid ? EntryType.adjusting : EntryType.general;

  bool get hasInterest => this == repayLoan;

  bool _cash(AccountModel a) => a.isCash;
  bool _prepaid(AccountModel a) =>
      a.subtype == AccountSubtype.currentAsset && !a.isCash && !a.isContra && a.name.toLowerCase().contains('prepaid');
  bool _loan(AccountModel a) =>
      (a.subtype == AccountSubtype.nonCurrentLiability ||
          (a.subtype == AccountSubtype.currentLiability && a.cashFlowActivity == CashFlowActivity.financing));
  bool _opex(AccountModel a) => a.subtype == AccountSubtype.operatingExpense;

  /// Accounts offered for the debit line.
  bool debitAllowed(AccountModel a) => switch (this) {
        buyEquipment => a.subtype == AccountSubtype.nonCurrentAsset && !a.isContra,
        takeLoan => _cash(a),
        repayLoan => _loan(a),
        depreciation => _opex(a) && a.name.toLowerCase().contains('depreciation'),
        prepay => _prepaid(a),
        usePrepaid => _opex(a),
      };

  /// Accounts offered for the credit line.
  bool creditAllowed(AccountModel a) => switch (this) {
        buyEquipment || repayLoan || prepay => _cash(a),
        takeLoan => _loan(a),
        depreciation => a.subtype == AccountSubtype.nonCurrentAsset && a.isContra,
        usePrepaid => _prepaid(a),
      };
}

/// Owned by the page.
class GuidedEntryViewModel extends BaseViewModel {
  GuidedEntryViewModel({
    required this.companyId,
    required this.template,
    DateTime? today,
    AccountRepository? accountRepository,
    JournalRepository? journalRepository,
  })  : date = Dates.dateOnly(today ?? DateTime.now()),
        _accounts = accountRepository ?? AccountRepository(),
        _journal = journalRepository ?? JournalRepository();

  final String companyId;
  final GuidedTemplate template;
  final AccountRepository _accounts;
  final JournalRepository _journal;

  List<AccountModel> accounts = const [];
  String? debitId;
  String? creditId;
  int amount = 0;

  /// Repay loan only: interest paid on top of the principal.
  int interest = 0;
  DateTime date;
  bool isLoading = false;
  bool isSaving = false;

  List<AccountModel> get debitChoices => [for (final a in accounts) if (a.isActive && template.debitAllowed(a)) a];
  List<AccountModel> get creditChoices => [for (final a in accounts) if (a.isActive && template.creditAllowed(a)) a];
  AccountModel? _account(String? id) => accounts.where((a) => a.id == id).firstOrNull;
  AccountModel? get _interestAccount =>
      accounts.where((a) => a.subtype == AccountSubtype.financeCost && a.isActive).firstOrNull;

  Future<void> start() async {
    isLoading = true;
    notifyListeners();
    final res = await _accounts.getAccounts(companyId: companyId);
    isLoading = false;
    if (!res.isComplete) {
      notify(res);
      return;
    }
    accounts = res.data ?? const [];
    debitId = debitChoices.firstOrNull?.id;
    creditId = (creditChoices.where((a) => a.systemKey == 'bank').firstOrNull ?? creditChoices.firstOrNull)?.id;
    notifyListeners();
  }

  void setDebit(String id) => _set(() => debitId = id);
  void setCredit(String id) => _set(() => creditId = id);
  void setAmount(int c) => _set(() => amount = c);
  void setInterest(int c) => _set(() => interest = c);
  void setDate(DateTime d) => _set(() => date = Dates.dateOnly(d));

  void _set(void Function() f) {
    f();
    notifyListeners();
  }

  bool get canSave =>
      amount > 0 &&
      _account(debitId) != null &&
      _account(creditId) != null &&
      debitId != creditId &&
      (interest == 0 || _interestAccount != null) &&
      !isSaving;

  /// The entry to post; interest (repay loan) is an extra debit, paid from
  /// the same cash account.
  List<EntryPreviewLine> get preview => [
        EntryPreviewLine(accountName: _account(debitId)?.name ?? '', debit: amount),
        if (template.hasInterest && interest > 0) EntryPreviewLine(accountName: _interestAccount?.name ?? '', debit: interest),
        EntryPreviewLine(accountName: _account(creditId)?.name ?? '', credit: amount + (template.hasInterest ? interest : 0)),
      ];

  Future<MyResponse<JournalEntryModel, dynamic>> save(String description) async {
    final debit = debitId, credit = creditId;
    if (!canSave || debit == null || credit == null) return MyResponse.error(S.current.validationAmount);
    isSaving = true;
    notifyListeners();
    final withInterest = template.hasInterest && interest > 0;
    final res = await _journal.saveEntry(
      companyId: companyId,
      post: true,
      draft: JournalEntryDraft(
        date: date,
        description: description,
        type: template.entryType,
        lines: [
          JournalLineDraft(key: 0, accountId: debit, debit: amount),
          if (withInterest) JournalLineDraft(key: 1, accountId: _interestAccount!.id, debit: interest),
          JournalLineDraft(key: 2, accountId: credit, credit: amount + (withInterest ? interest : 0)),
        ],
      ),
    );
    isSaving = false;
    notify(res);
    return res;
  }
}
