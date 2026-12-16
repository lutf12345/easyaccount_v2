import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../viewmodel/accounts/chart_of_accounts_view_model.dart';
import '../../widgets/custom_text_form_field.dart';
import 'account_labels.dart';

/// Searchable list of the account template library, grouped by plain-language
/// section. Pops the chosen template.
class AccountTemplatePicker extends StatefulWidget {
  const AccountTemplatePicker({super.key});

  static Future<AccountTemplateModel?> show(BuildContext context) => showDialog<AccountTemplateModel>(
        context: context,
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<ChartOfAccountsViewModel>(),
          child: const AccountTemplatePicker(),
        ),
      );

  @override
  State<AccountTemplatePicker> createState() => _AccountTemplatePickerState();
}

class _AccountTemplatePickerState extends State<AccountTemplatePicker> {
  final _search = TextEditingController();
  late final Future<List<AccountTemplateModel>> _templates =
      context.read<ChartOfAccountsViewModel>().loadTemplates();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizer.sp16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Padding(
          padding: EdgeInsets.all(AppSizer.sp16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.templatePickerTitle,
                      style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: l10n.actionCancel,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              CustomTextFormField(
                '',
                controller: _search,
                hintText: l10n.templateSearchHint,
                prefixIcon: const Icon(Icons.search),
                autoCorrect: false,
                marginBottom: AppSizer.sp8,
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              ),
              Expanded(
                child: FutureBuilder<List<AccountTemplateModel>>(
                  future: _templates,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final matches = [
                      for (final t in snapshot.data ?? const <AccountTemplateModel>[])
                        if (!t.subtype.isCompanyOnly && (_query.isEmpty || t.name.toLowerCase().contains(_query))) t,
                    ];
                    if (matches.isEmpty) {
                      return Center(
                        child: Text(
                          l10n.templateNoMatch,
                          textAlign: TextAlign.center,
                          style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                        ),
                      );
                    }
                    final rows = <Widget>[];
                    AccountSubtype? group;
                    for (final t in matches) {
                      if (t.subtype != group) {
                        group = t.subtype;
                        rows.add(Padding(
                          padding: EdgeInsets.only(top: AppSizer.sp12, bottom: AppSizer.sp4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.subtype.section(context),
                                style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${t.type.label(context)} · ${t.subtype.label(context)}',
                                style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                              ),
                            ],
                          ),
                        ));
                      }
                      rows.add(ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: AppSizer.sp8),
                        title: Text(t.name, style: textTheme.labelLarge),
                        trailing: t.isContra
                            ? Text(l10n.contraLabel,
                                style: textTheme.labelSmall?.copyWith(color: CustomColors.textWarning))
                            : null,
                        onTap: () => Navigator.of(context).pop(t),
                      ));
                    }
                    return ListView(children: rows);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
