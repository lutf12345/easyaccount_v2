import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/journal/journal_entry_model.dart';
import '../../../model/shop/payment_method_model.dart';

extension PaymentKindLabel on PaymentKind {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      PaymentKind.cash => l10n.paymentKindCash,
      PaymentKind.duitnowQr => l10n.paymentKindDuitnow,
      PaymentKind.card => l10n.paymentKindCard,
      PaymentKind.bankTransfer => l10n.paymentKindBank,
      PaymentKind.ewallet => l10n.paymentKindEwallet,
    };
  }

  IconData get icon => switch (this) {
        PaymentKind.cash => Icons.payments_outlined,
        PaymentKind.duitnowQr => Icons.qr_code_2,
        PaymentKind.card => Icons.credit_card,
        PaymentKind.bankTransfer => Icons.account_balance_outlined,
        PaymentKind.ewallet => Icons.account_balance_wallet_outlined,
      };
}

extension EntrySourceLabel on EntrySource {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      EntrySource.manual => l10n.entrySourceManual,
      EntrySource.opening => l10n.entrySourceOpening,
      EntrySource.owner => l10n.entrySourceOwner,
      EntrySource.sale => l10n.entrySourceSale,
      EntrySource.saleCogs => l10n.entrySourceSaleCogs,
      EntrySource.expense => l10n.entrySourceExpense,
      EntrySource.stockPurchase => l10n.entrySourceStockPurchase,
      EntrySource.stockAdjustment => l10n.entrySourceStockAdjustment,
    };
  }

  IconData get icon => switch (this) {
        EntrySource.manual => Icons.edit_note,
        EntrySource.opening => Icons.flag_outlined,
        EntrySource.owner => Icons.person_outline,
        EntrySource.sale => Icons.point_of_sale,
        EntrySource.saleCogs => Icons.lunch_dining_outlined,
        EntrySource.expense => Icons.receipt_long_outlined,
        EntrySource.stockPurchase => Icons.inventory_2_outlined,
        EntrySource.stockAdjustment => Icons.tune,
      };
}
