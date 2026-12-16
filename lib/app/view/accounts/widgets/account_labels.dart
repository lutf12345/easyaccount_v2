import 'package:flutter/widgets.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';

extension AccountTypeLabel on AccountType {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      AccountType.asset => l10n.accountTypeAsset,
      AccountType.liability => l10n.accountTypeLiability,
      AccountType.equity => l10n.accountTypeEquity,
      AccountType.revenue => l10n.accountTypeRevenue,
      AccountType.expense => l10n.accountTypeExpense,
    };
  }
}

extension BalanceSideLabel on BalanceSide {
  String label(BuildContext context) =>
      this == BalanceSide.debit ? context.l10n.balanceDebit : context.l10n.balanceCredit;
}

extension AccountSubtypeLabel on AccountSubtype {
  /// Formal name, as in the statements: "Current assets".
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      AccountSubtype.currentAsset => l10n.accountSubtypeCurrentAsset,
      AccountSubtype.nonCurrentAsset => l10n.accountSubtypeNonCurrentAsset,
      AccountSubtype.intangibleAsset => l10n.accountSubtypeIntangibleAsset,
      AccountSubtype.longTermInvestment => l10n.accountSubtypeLongTermInvestment,
      AccountSubtype.currentLiability => l10n.accountSubtypeCurrentLiability,
      AccountSubtype.nonCurrentLiability => l10n.accountSubtypeNonCurrentLiability,
      AccountSubtype.capital => l10n.accountSubtypeCapital,
      AccountSubtype.drawings => l10n.accountSubtypeDrawings,
      AccountSubtype.incomeSummary => l10n.accountSubtypeIncomeSummary,
      AccountSubtype.shareCapital => l10n.accountSubtypeShareCapital,
      AccountSubtype.reserve => l10n.accountSubtypeReserve,
      AccountSubtype.retainedEarnings => l10n.accountSubtypeRetainedEarnings,
      AccountSubtype.dividends => l10n.accountSubtypeDividends,
      AccountSubtype.sales => l10n.accountSubtypeSales,
      AccountSubtype.salesContra => l10n.accountSubtypeSalesContra,
      AccountSubtype.otherIncome => l10n.accountSubtypeOtherIncome,
      AccountSubtype.costOfSales => l10n.accountSubtypeCostOfSales,
      AccountSubtype.operatingExpense => l10n.accountSubtypeOperatingExpense,
      AccountSubtype.financeCost => l10n.accountSubtypeFinanceCost,
      AccountSubtype.taxExpense => l10n.accountSubtypeTaxExpense,
    };
  }

  /// Plain-language name for non-accountants: "Cash, stock and money owed to you".
  String section(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      AccountSubtype.currentAsset => l10n.accountSectionCurrentAsset,
      AccountSubtype.nonCurrentAsset => l10n.accountSectionNonCurrentAsset,
      AccountSubtype.intangibleAsset => l10n.accountSectionIntangibleAsset,
      AccountSubtype.longTermInvestment => l10n.accountSectionLongTermInvestment,
      AccountSubtype.currentLiability => l10n.accountSectionCurrentLiability,
      AccountSubtype.nonCurrentLiability => l10n.accountSectionNonCurrentLiability,
      AccountSubtype.capital => l10n.accountSectionCapital,
      AccountSubtype.drawings => l10n.accountSectionDrawings,
      AccountSubtype.incomeSummary => l10n.accountSectionIncomeSummary,
      AccountSubtype.shareCapital => l10n.accountSectionShareCapital,
      AccountSubtype.reserve => l10n.accountSectionReserve,
      AccountSubtype.retainedEarnings => l10n.accountSectionRetainedEarnings,
      AccountSubtype.dividends => l10n.accountSectionDividends,
      AccountSubtype.sales => l10n.accountSectionSales,
      AccountSubtype.salesContra => l10n.accountSectionSalesContra,
      AccountSubtype.otherIncome => l10n.accountSectionOtherIncome,
      AccountSubtype.costOfSales => l10n.accountSectionCostOfSales,
      AccountSubtype.operatingExpense => l10n.accountSectionOperatingExpense,
      AccountSubtype.financeCost => l10n.accountSectionFinanceCost,
      AccountSubtype.taxExpense => l10n.accountSectionTaxExpense,
    };
  }
}
