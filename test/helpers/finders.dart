import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/view/widgets/custom_text_form_field.dart';

/// The editable text inside the [CustomTextFormField] labelled [title].
/// Its label sits above the field, so `widgetWithText` can't find it.
Finder textFieldTitled(String title) => find.descendant(
      of: find.byWidgetPredicate((w) => w is CustomTextFormField && w.title == title),
      matching: find.byType(TextField),
    );
