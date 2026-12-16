import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../accounts/widgets/account_labels.dart';
import '../../widgets/custom_text_form_field.dart';
import '../../widgets/form_fields.dart';

/// Looks like a text field; opens a searchable list of accounts.
class AccountPickerField extends StatelessWidget {
  const AccountPickerField({
    required this.accounts,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
    super.key,
  });

  /// The accounts that can be picked (active ones).
  final List<AccountModel> accounts;

  /// May be inactive (an old draft); it still displays.
  final AccountModel? selected;
  final ValueChanged<AccountModel> onSelected;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<AccountModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizer.sp16)),
      ),
      builder: (_) => _AccountPickerSheet(accounts: accounts),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selected = this.selected;
    return LabeledField(
      l10n.accountLabel,
      isRequired: true,
      marginBottom: 0,
      child: InkWell(
        onTap: enabled
            ? () {
                FocusScope.of(context).unfocus();
                _open(context);
              }
            : null,
        borderRadius: BorderRadius.circular(AppSizer.sp8),
        child: InputDecorator(
          decoration: appInputDecoration(suffixIcon: const Icon(Icons.arrow_drop_down)),
          isEmpty: selected == null,
          child: selected == null
              ? null
              : Text(
                  '${selected.code}  ${selected.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
        ),
      ),
    );
  }
}

class _AccountPickerSheet extends StatefulWidget {
  const _AccountPickerSheet({required this.accounts});

  final List<AccountModel> accounts;

  @override
  State<_AccountPickerSheet> createState() => _AccountPickerSheetState();
}

class _AccountPickerSheetState extends State<_AccountPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final q = _query.trim().toLowerCase();
    final matches = widget.accounts
        .where((a) => q.isEmpty || a.code.toLowerCase().contains(q) || a.name.toLowerCase().contains(q))
        .toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(AppSizer.sp16),
            child: CustomTextFormField(
              '',
              autofocus: true,
              hintText: l10n.searchAccountsHint,
              prefixIcon: const Icon(Icons.search),
              textInputAction: TextInputAction.search,
              autoCorrect: false,
              marginBottom: 0,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? Center(child: Text(l10n.noAccountsFound, style: textTheme.labelMedium))
                : ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, i) {
                      final a = matches[i];
                      final showHeader = i == 0 || matches[i - 1].type != a.type;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showHeader)
                            Container(
                              color: CustomColors.surfaceSubdued,
                              padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16, vertical: AppSizer.sp6),
                              child: Text(
                                a.type.label(context),
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: CustomColors.textSecondary,
                                ),
                              ),
                            ),
                          ListTile(
                            dense: true,
                            leading: SizedBox(
                              width: AppSizer.sp48,
                              child: Text(
                                a.code,
                                style: textTheme.labelLarge?.copyWith(
                                  fontFamily: FontFamily.robotoMono.family,
                                  color: CustomColors.textPrimary,
                                ),
                              ),
                            ),
                            title: Text(a.name, style: textTheme.labelLarge),
                            trailing: Text(
                              a.normalBalance.label(context),
                              style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                            ),
                            onTap: () => Navigator.of(context).pop(a),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
