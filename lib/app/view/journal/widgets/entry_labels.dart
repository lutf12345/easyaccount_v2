import 'package:flutter/widgets.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/journal/journal_entry_model.dart';
import '../../../repository/journal_repository.dart';

extension EntryTypeLabel on EntryType {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      EntryType.general => l10n.entryTypeGeneral,
      EntryType.adjusting => l10n.entryTypeAdjusting,
      EntryType.closing => l10n.entryTypeClosing,
      EntryType.reversing => l10n.entryTypeReversing,
    };
  }
}

extension JournalFilterLabel on JournalFilter {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      JournalFilter.all => l10n.filterAll,
      JournalFilter.draft => l10n.filterDrafts,
      JournalFilter.posted => l10n.filterPosted,
    };
  }
}
