import 'package:flutter/material.dart';

import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/responsive.dart';

/// One row of a hub list: icon, title, plain-language subtitle.
typedef HubItem = ({IconData icon, String title, String subtitle, VoidCallback onTap});

/// Sections of tappable rows, used by the Reports, Books and More tabs.
class HubList extends StatelessWidget {
  const HubList({required this.sections, super.key});

  /// (heading or null, items).
  final List<(String?, List<HubItem>)> sections;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: EdgeInsets.all(AppSizer.sp16),
      children: [
        for (final (heading, items) in sections)
          ResponsiveCenter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (heading != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(AppSizer.sp4, AppSizer.sp8, AppSizer.sp4, AppSizer.sp8),
                    child: Text(heading, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (i, item) in items.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          leading: Icon(item.icon, color: CustomColors.iconPrimary),
                          title: Text(item.title, style: textTheme.labelLarge),
                          subtitle: Text(
                            item.subtitle,
                            style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: item.onTap,
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: AppSizer.sp8),
              ],
            ),
          ),
      ],
    );
  }
}
