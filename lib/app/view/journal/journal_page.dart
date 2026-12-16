import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/journal/journal_entry_model.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../repository/journal_repository.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../../viewmodel/journal/journal_view_model.dart';
import '../base_stateful_page.dart';
import '../widgets/app_date_picker.dart';
import 'journal_entry_form_page.dart';
import 'widgets/entry_labels.dart';
import 'widgets/journal_entry_card.dart';
import '../reports/widgets/export_pdf_button.dart';
import '../../utils/report_pdf.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/alert_dialog.dart';
import '../widgets/expanded_button.dart';

class JournalPage extends BaseStatefulPage {
  const JournalPage({super.key});

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends BaseStatefulState<JournalPage> {
  ErrorModel? _urgentErrorObservable;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<JournalViewModel>();
      vm.reset(); // global VM: start each visit fresh
      await vm.load();
    });
  }

  @override
  ErrorModel? urgentError() => _urgentErrorObservable;

  /// The export button prints the entries currently listed (filter and
  /// pages loaded).
  @override
  PreferredSizeWidget? appbar() => AppBar(
        title: Text(context.l10n.journalTitle),
        actions: [
          Consumer<JournalViewModel>(
            builder: (context, vm, _) {
              final entries = vm.state.entries;
              return ExportPdfButton(
                fileName:
                    pdfFileName(context.l10n.journalTitle, DateTime.now()),
                build: entries.isEmpty
                    ? null
                    : (pdf) => pdf.journal(entries,
                        subtitle: vm.state.filter.label(context)),
              );
            },
          ),
        ],
      );

  @override
  Widget? floatingActionButton() {
    final canEdit =
        context.select<CompanyViewModel, bool>((vm) => vm.state.canEditBooks);
    if (!canEdit) return null;
    return FloatingActionButton.extended(
      // Home tabs stay alive together; each FAB needs its own hero tag.
      heroTag: 'journal-fab',
      backgroundColor: CustomColors.actionPrimaryDefault,
      onPressed: () => _openForm(),
      icon: const Icon(Icons.add),
      label: Text(context.l10n.actionNewEntry),
    );
  }

  Future<void> _openForm([JournalEntryModel? draft]) async {
    final saved = await JournalEntryFormPage.open(context, entry: draft);
    if (!mounted || saved == null) return;
    context.read<JournalViewModel>().upsert(saved);
    final no = saved.entryNo;
    showSnackBarMessage(no == null
        ? context.l10n.entrySaved
        : context.l10n.entryPosted(formatEntryNo(no)));
  }

  Future<void> _onAction(JournalEntryModel entry, EntryAction action) async {
    final vm = context.read<JournalViewModel>();
    final l10n = context.l10n;
    switch (action) {
      case EntryAction.edit:
        await _openForm(entry);
      case EntryAction.post:
        if (!await _confirm(l10n.postEntryTitle, l10n.postEntryMessage, l10n.actionPost)) {
          return;
        }
        final posted = await vm.post(entry);
        final no = posted?.entryNo;
        if (!mounted || no == null) return;
        showSnackBarMessage(l10n.entryPosted(formatEntryNo(no)));
      case EntryAction.delete:
        if (!await _confirm(l10n.deleteDraftTitle, l10n.deleteDraftMessage, l10n.actionDelete)) {
          return;
        }
        final deleted = await vm.deleteDraft(entry);
        if (!mounted || !deleted) return;
        showSnackBarMessage(l10n.entryDeleted);
      case EntryAction.reverse:
        await _reverse(entry);
    }
  }

  /// Asks for the reversal date (on or after the original), then posts it.
  Future<void> _reverse(JournalEntryModel entry) async {
    final l10n = context.l10n;
    final no = entry.entryNo;
    if (no == null) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var date = today.isBefore(entry.date) ? entry.date : today;

    while (true) {
      if (!mounted) return;
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AppAlertDialog(
          title: l10n.reverseEntryTitle(formatEntryNo(no)),
          description: l10n.reverseEntryMessage(date),
          actions: [
            ExpandedButton(
              theme: ExpandedButtonTheme.primary,
              title: l10n.actionReverse,
              onPressed: () => Navigator.of(dialogContext).pop('ok'),
            ),
            ExpandedButton(
              showBorder: true,
              theme: ExpandedButtonTheme.normal,
              title: l10n.actionChangeDate,
              onPressed: () => Navigator.of(dialogContext).pop('date'),
            ),
            ExpandedButton(
              showBorder: true,
              theme: ExpandedButtonTheme.normal,
              title: l10n.actionCancel,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      if (choice == 'ok') break;
      final picked = await showAppDatePicker(
        context,
        title: l10n.reversalDateHelp,
        initialDate: date,
        firstDate: entry.date,
      );
      if (picked != null) date = picked;
    }

    if (!mounted) return;
    final reversal =
        await context.read<JournalViewModel>().reverse(entry, date);
    final newNo = reversal?.entryNo;
    if (!mounted || newNo == null) return;
    showSnackBarMessage(l10n.entryReversed(formatEntryNo(newNo)));
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: title,
        description: message,
        confirmButtonText: action,
      ),
    );
    return ok ?? false;
  }

  @override
  Widget body() {
    _urgentErrorObservable =
        context.select<JournalViewModel, ErrorModel>((vm) => vm.urgentError);
    final response =
        context.select<JournalViewModel, MyResponse<dynamic, dynamic>>(
            (vm) => vm.response);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || response.status != ResponseStatus.ERROR) return;
      showErrorAlertDialog<void>(response: response);
      context.read<JournalViewModel>().consumed();
    });

    final isLoading =
        context.select<JournalViewModel, bool>((vm) => vm.state.isLoading);
    final canEdit =
        context.select<CompanyViewModel, bool>((vm) => vm.state.canEditBooks);

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () => context.read<JournalViewModel>().load(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                  child: ResponsiveCenter(maxWidth: 960, child: _filters())),
              _entries(canEdit),
              SliverToBoxAdapter(child: SizedBox(height: AppSizer.sp96)),
            ],
          ),
        ),
        if (isLoading) buildLoadingIndicator(),
      ],
    );
  }

  Widget _filters() {
    final filter = context
        .select<JournalViewModel, JournalFilter>((vm) => vm.state.filter);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          AppSizer.sp16, AppSizer.sp12, AppSizer.sp16, AppSizer.sp4),
      child: Wrap(
        spacing: AppSizer.sp8,
        children: [
          for (final f in JournalFilter.values)
            AppChoiceChip(
              label: Text(f.label(context)),
              selected: f == filter,
              onSelected: (_) => context.read<JournalViewModel>().setFilter(f),
            ),
        ],
      ),
    );
  }

  Widget _entries(bool canEdit) => Consumer<JournalViewModel>(
        builder: (context, vm, _) {
          final state = vm.state;
          final textTheme = Theme.of(context).textTheme;
          if (state.entries.isEmpty) {
            return SliverFillRemaining(
              hasScrollBody: false,
              child: state.hasLoaded
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(AppSizer.sp24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.menu_book_outlined,
                                size: AppSizer.sp48,
                                color: CustomColors.iconDefault),
                            SizedBox(height: AppSizer.sp12),
                            Text(context.l10n.noEntries,
                                style: textTheme.labelLarge),
                            if (canEdit) ...[
                              SizedBox(height: AppSizer.sp4),
                              Text(
                                context.l10n.noEntriesHint,
                                textAlign: TextAlign.center,
                                style: textTheme.labelMedium?.copyWith(
                                    color: CustomColors.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            );
          }
          return SliverList.builder(
            itemCount: state.entries.length + (state.hasMore ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == state.entries.length) {
                return Padding(
                  padding: EdgeInsets.all(AppSizer.sp8),
                  child: Center(
                    child: state.isLoadingMore
                        ? const CircularProgressIndicator()
                        : OutlinedButton(
                            onPressed: vm.loadMore,
                            child: Text(context.l10n.actionLoadMore)),
                  ),
                );
              }
              final entry = state.entries[i];
              return ResponsiveCenter(
                maxWidth: 960,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      AppSizer.sp16, AppSizer.sp6, AppSizer.sp16, AppSizer.sp6),
                  child: JournalEntryCard(
                    key: ValueKey(entry.id),
                    entry: entry,
                    isBusy: state.busyEntryId == entry.id,
                    onAction: canEdit ? (a) => _onAction(entry, a) : null,
                  ),
                ),
              );
            },
          );
        },
      );
}
