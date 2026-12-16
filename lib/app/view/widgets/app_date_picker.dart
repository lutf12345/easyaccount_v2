import 'package:cupertino_calendar_picker/cupertino_calendar_picker.dart';
import 'package:flutter/material.dart';

import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';

/// The app's date picker (Cupertino calendar). Returns the picked day
/// (time stripped), or null when dismissed.
///
/// Pass the tapped field's [context] — e.g. a `Builder` around it — and the
/// calendar pops up next to that field. With [title] (or when [context] has
/// no laid-out box) it opens centered in a dialog instead, for flows that
/// aren't started from a field.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
  String? title,
}) async {
  final first = DateUtils.dateOnly(firstDate ?? DateTime(2000));
  final last = DateUtils.dateOnly(lastDate ?? DateTime(2100));
  // The package asserts that the initial date is in range.
  var initial = DateUtils.dateOnly(initialDate);
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;

  final box = context.findRenderObject();
  final anchor = box is RenderBox && box.hasSize ? box : null;

  final DateTime? picked;
  if (title == null && anchor != null) {
    picked = await showCupertinoCalendarPicker(
      context,
      widgetRenderBox: anchor,
      minimumDateTime: first,
      maximumDateTime: last,
      initialDateTime: initial,
      mainColor: CustomColors.actionPrimaryDefault,
      barrierColor: Colors.black12,
      dismissBehavior: CalendarDismissBehavior.onOusideTapOrDateSelect,
    );
  } else {
    picked = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: CustomColors.surfaceDefault,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizer.sp16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: EdgeInsets.all(AppSizer.sp8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(AppSizer.sp12, AppSizer.sp8, AppSizer.sp12, 0),
                    child: Text(title, style: Theme.of(dialogContext).textTheme.labelLarge),
                  ),
                CupertinoCalendar(
                  minimumDateTime: first,
                  maximumDateTime: last,
                  initialDateTime: initial,
                  mainColor: CustomColors.actionPrimaryDefault,
                  maxWidth: 340,
                  onDateSelected: (d) => Navigator.of(dialogContext).pop(d),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  return picked == null ? null : DateUtils.dateOnly(picked);
}
