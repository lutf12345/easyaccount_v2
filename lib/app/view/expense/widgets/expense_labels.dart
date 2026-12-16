import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/expense/expense_models.dart';

/// Icons a category can use, by the name stored in `expense_categories.icon`.
const Map<String, IconData> expenseIcons = {
  'store': Icons.storefront_outlined,
  'bolt': Icons.bolt,
  'water': Icons.water_drop_outlined,
  'gas': Icons.local_fire_department_outlined,
  'wifi': Icons.wifi,
  'people': Icons.groups_outlined,
  'badge': Icons.badge_outlined,
  'takeout': Icons.takeout_dining_outlined,
  'build': Icons.build_outlined,
  'cleaning': Icons.cleaning_services_outlined,
  'campaign': Icons.campaign_outlined,
  'delivery': Icons.delivery_dining_outlined,
  'percent': Icons.percent,
  'card': Icons.credit_card,
  'bank': Icons.account_balance_outlined,
  'licence': Icons.verified_outlined,
  'shield': Icons.shield_outlined,
  'receipt': Icons.receipt_long_outlined,
};

extension ExpenseCategoryLabel on ExpenseCategoryModel {
  /// Built-in categories in the user's language; the user's own as typed.
  String label(BuildContext context) => key == null ? name : context.l10n.expenseCategoryName(key!);

  IconData get iconData => expenseIcons[icon] ?? Icons.receipt_long_outlined;
}

extension ExpenseStatusLabel on ExpenseStatus {
  String label(BuildContext context) => switch (this) {
        ExpenseStatus.paid => context.l10n.statusPaid,
        ExpenseStatus.unpaid => context.l10n.statusUnpaid,
        ExpenseStatus.voided => context.l10n.statusVoided,
      };
}
