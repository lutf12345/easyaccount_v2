import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/sales/sales_models.dart';

extension ProductCategoryLabel on ProductCategoryModel {
  /// Built-in categories in the user's language; the user's own as typed.
  String label(BuildContext context) => key == null ? name : context.l10n.productCategoryName(key!);
}

extension SaleStatusLabel on SaleStatus {
  String? label(BuildContext context) => switch (this) {
        SaleStatus.completed => null,
        SaleStatus.voided => context.l10n.statusVoided,
        SaleStatus.refunded => context.l10n.saleStatusRefunded,
      };
}
