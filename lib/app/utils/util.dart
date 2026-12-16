import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:logging/logging.dart';
import 'package:upsi_accounting/app/utils/app_sizer.dart';
import 'package:upsi_accounting/app/utils/constant.dart';

class WidgetUtil {
  static void showFullScreenRoundedBottomSheet(
    BuildContext context,
    Widget child,
  ) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (_) => FractionallySizedBox(
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
            child: ColoredBox(
              color: Colors.white,
              child: child,
            ),
          ),
        ),
      );

  static Future<bool?> showRoundedBottomSheet(
    BuildContext context, {
    required Widget Function(BuildContext) builder,
    bool isDismissible = true,
  }) =>
      showModalBottomSheet<bool?>(
        context: context,
        isScrollControlled: false,
        enableDrag: false,
        isDismissible: isDismissible,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(10),
          ),
        ),
        builder: (context) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: builder.call(context),
          ),
        ),
      );

  static Future<bool?> showRoundedBottomSheet2(
    BuildContext context, {
    bool isDismissible = true,
    required Function(void) onCloseFunction,
    required Widget Function(BuildContext) builder,
    double? heightFactor,
    bool fractionallySizedBox = true,
  }) =>
      showModalBottomSheet<bool?>(
        context: context,
        isScrollControlled: true,
        isDismissible: isDismissible,
        scrollControlDisabledMaxHeightRatio: 1 / 4,
        enableDrag: false,
        backgroundColor: Colors.white,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(10),
          ),
        ),
        builder: (context) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: fractionallySizedBox
                ? FractionallySizedBox(
                    heightFactor: heightFactor ??
                        0.5, // Set modal height to 50% of screen height
                    child: builder.call(context),
                  )
                : builder.call(context),
          ),
        ),
      ).whenComplete(() {
        onCloseFunction.call(context);
      });

  static Future<bool?> showUndismissableRoundedBottomSheet(
    BuildContext context, {
    required Widget Function(BuildContext) builder,
  }) =>
      showModalBottomSheet<bool?>(
        context: context,
        isScrollControlled: false,
        enableDrag: false,
        isDismissible: false,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(10),
          ),
        ),
        builder: (context) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: builder.call(context),
          ),
        ),
      );

  static Future<bool?> showRoundedBottomSheetDynamicHeight(
    BuildContext context, {
    required Widget Function(BuildContext) builder,
    double? bottomPadding,
  }) =>
      showModalBottomSheet<bool?>(
        context: context,
        isScrollControlled: true,
        enableDrag: false,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(10),
            topRight: Radius.circular(10),
          ),
        ),
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.only(
                bottom: bottomPadding ?? 0,
              ),
              child: builder.call(context),
            ),
          ],
        ),
      );

  static void copyToClipboard(String text) {
    Clipboard.setData(
      ClipboardData(text: text),
    );
  }

  static Future<void> showSnackBarMessage(BuildContext context, String message,
      {Color? backgroundColor, TextStyle? textStyle}) async {
    final snackBar = SnackBar(
      content: Text(
        message,
        style: textStyle ?? const TextStyle(color: Colors.white),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      backgroundColor: backgroundColor ?? CustomColors.textDefault,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      duration: const Duration(seconds: 3),
      showCloseIcon: true,
      closeIconColor: Colors.white,
    );

    try {
      await ScaffoldMessenger.of(context).showSnackBar(snackBar);
    } catch (e) {
      Logger('$WidgetUtil').info('Failed to show Snackbar: $e');
    }
  }

  static Future<T?> showBottomSheetWithTitleFrame<T>({
    required BuildContext context,
    required String title,
    required Widget child,
    double? heightFactor,
  }) {
    final theme = Theme.of(context);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppSizer.sp12),
          topRight: Radius.circular(AppSizer.sp12),
        ),
      ),
      builder: (modalContext) {
        final mediaQuery = MediaQuery.of(modalContext);
        final content = Column(
          mainAxisSize:
              heightFactor != null ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.all(AppSizer.sp16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(modalContext),
                    icon: const Icon(
                      Icons.close,
                      color: CustomColors.textSecondary,
                    ),
                    iconSize: AppSizer.sp24,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            Divider(
              height: AppSizer.sp1,
              thickness: AppSizer.sp1,
              color: CustomColors.dividerColor,
            ),
            if (heightFactor != null) Expanded(child: child) else child,
          ],
        );
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
            child: heightFactor != null
                ? SizedBox(
                    height: mediaQuery.size.height * heightFactor,
                    child: content,
                  )
                : content,
          ),
        );
      },
    );
  }
}

class GroupListUtil {
  static bool shouldShowGroupHeader(
    int index,
    String? previousItemDate,
    String? currentItemDate,
  ) {
    if (index == 0) {
      return true;
    }

    if (previousItemDate == null || currentItemDate == null) {
      return false;
    }

    if (previousItemDate != currentItemDate) {
      return true;
    }

    return false;
  }
}

extension DynamicParsing on dynamic {
  String parseString() => this != null ? toString() : '';

  int parseInt() => this != null ? (int.tryParse(toString()) ?? 0) : 0;

  double parseDouble() =>
      this != null ? (double.tryParse(toString()) ?? 0.0) : 0.0;

  bool parseBool() {
    if (this != null) {
      return this as bool;
    } else {
      return false;
    }
  }
}

extension JsonParsing on dynamic {
  String toJson() => jsonEncode(this);
  Map<String, dynamic> fromJson() =>
      jsonDecode(toString()) as Map<String, dynamic>;
}

extension NumberParsing on String {
  bool isNumeric() {
    return double.tryParse(this) != null;
  }

  double? getDoubleOrNull() {
    if (isEmpty) {
      return null;
    }
    return double.parse(this);
  }
}

extension StringCurrencyConversion on String {
  double? getBaseCurrencyAmount(double baseCurrency) {
    final amount = getDoubleOrNull();

    if (amount == null) {
      return null;
    }
    return amount.getBaseCurrencyAmount(baseCurrency);
  }

  double? getQuoteCurrencyAmount(double baseCurrency) {
    final amount = getDoubleOrNull();

    if (amount == null) {
      return null;
    }
    return amount.getQuoteCurrencyAmount(baseCurrency);
  }
}

extension Conversion on double {
  double getBaseCurrencyAmount(double baseCurrency) {
    return this * baseCurrency;
  }

  double getQuoteCurrencyAmount(double baseCurrency) {
    return this / baseCurrency;
  }
}

extension NumberFormatter on double {
  double noRoundUp({int decimalPlace = 2}) {
    if (!isFinite) {
      return 0.0; // Return 0.0 for Infinity and NaN cases
    }

    // double.toString() uses scientific notation for very small/large values
    // (e.g. 1.3e-7 → "1.3e-7"). Truncating after '.' then yields invalid
    // strings like "1.3e-", which throw FormatException in double.parse.
    // App precision is capped at DecimalPlaces.max (8).
    var numString = toString();
    if (numString.contains('e') || numString.contains('E')) {
      numString = toStringAsFixed(DecimalPlaces.max);
    }

    if (numString.contains('.')) {
      final parts = numString.split('.');
      var decimalPart = parts[1];
      if (decimalPlace <= decimalPart.length) {
        decimalPart = decimalPart.substring(0, decimalPlace);
      }
      numString = '${parts[0]}.$decimalPart';
    }

    return double.parse(numString);
  }

  ///e.g. `toThousandSeperator(decimalPlace: 2)` will generate `#,###,##0.00` format
  ///
  ///e.g. `toThousandSeperator(decimalPlace: 4)` will generate `#,###,##0.00##` format
  ///
  ///e.g. `toThousandSeperator(decimalPlace: 4, removeTrailingZeros: false)` will generate `#,###,##0.0000` format
  ///
  ///`#` A single digit, omitted if the value is zero
  ///
  ///For more information, check util_test.dart and https://api.flutter.dev/flutter/intl/NumberFormat-class.html.
  String toThousandSeperator({
    int? decimalPlace,
    bool? removeTrailingZeros = true,
    bool? roundup = true,
  }) {
    try {
      final numOfDecimalPlaces = decimalPlace ?? DecimalPlaces.min;
      num rawNumber = this;

      if (!(roundup ?? true)) {
        rawNumber = noRoundUp(decimalPlace: numOfDecimalPlaces);
      }

      final decimalStringFormat = getDecimalStringPattern(
        numOfDecimalPlaces,
        removeTrailingZeros: removeTrailingZeros,
      );

      final formatter = NumberFormat('#,###,##0$decimalStringFormat');
      return formatter.format(rawNumber);
    } catch (e) {
      // Simple fallback in case of formatting error
      return toStringAsFixed(decimalPlace ?? DecimalPlaces.min);
    }
  }

  String toMyrThousandSeperator() {
    return toThousandSeperator(
      roundup: MyrAmountFormat.roundup,
      decimalPlace: MyrAmountFormat.decimalPlace,
      removeTrailingZeros: MyrAmountFormat.removeTrailingZeros,
    );
  }

  String getDecimalStringPattern(
    int decimalPlace, {
    bool? removeTrailingZeros = true,
  }) {
    var decimalStringFormat = '';
    if (decimalPlace > 0) {
      decimalStringFormat = '.0';
      for (var i = 1; i < decimalPlace; i++) {
        if (i == 1) {
          decimalStringFormat += '0';
        } else {
          decimalStringFormat += removeTrailingZeros! ? '#' : '0';
        }
      }
    }
    return decimalStringFormat;
  }
}

extension DateTimeParsing on DateTime {
  String withFormat(String formatString) {
    return DateFormat(formatString).format(this);
  }

  DateTime getEarliestTimeWithDate() {
    return DateTime(year, month, day);
  }
}

extension StringDateTimeParsing on String {
  String toUtcString() {
    if (this.endsWith('Z') || this.endsWith('z')) {
      return this;
    }
    return '${this}z';
  }

  String? withDateFormat(
    String formatString, {
    bool convertToLocal = true,
    bool toUTC = true,
  }) {
    final parsed = DateTime.tryParse(toUTC ? toUtcString() : this);
    if (parsed != null) {
      return DateFormat(formatString)
          .format(convertToLocal ? parsed.toLocal() : parsed);
    }
    return null;
  }
}

extension EmailValidator on String {
  bool isValidEmail() {
    return RegExp(
            r'^(([^<>()[\]\\.,;:\s@\"]+(\.[^<>()[\]\\.,;:\s@\"]+)*)|(\".+\"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$')
        .hasMatch(this);
  }
}

extension GetOrNull<T> on List<T> {
  T? getOrNull(int index) {
    if (index >= 0 && index <= length - 1) {
      return this[index];
    }
    return null;
  }
}

extension NullableStringExtensions on String? {
  bool isEmptyOrNull() {
    return (this ?? '').isEmpty;
  }
}

extension StringCasingExtension on String {
  String toCapitalized() =>
      length > 0 ? '${this[0].toUpperCase()}${substring(1).toLowerCase()}' : '';
  String toTitleCase() => replaceAll(RegExp(' +'), ' ')
      .split(' ')
      .map((str) => str.toCapitalized())
      .join(' ');
}

extension CustomTextInputFormatter on String {
  bool shouldFormatLeadingZero() {
    return length > 1 && this[0] == '0' && this[1].isNumeric();
  }

  bool shouldFormatLeadingDecimal() {
    if (length == 1) {
      return this[0] == '.';
    }
    return false;
  }

  String formatLeadingDecimal() {
    return '0.';
  }

  String removeLeadingZero() {
    if (isNotEmpty && this[0] == '0') {
      return substring(1);
    }
    return this;
  }
}

extension ConvertBytes on int {
  String formatBytesInDecimal(int decimals) {
    if (this <= 0) return '0B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB', 'PB', 'EB', 'ZB', 'YB'];
    final i = (log(this) / log(1000)).floor();
    return ((this / pow(1000, i)).toStringAsFixed(decimals)) + suffixes[i];
  }

  String formatBytesInBinary(int decimals) {
    if (this <= 0) return '0B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB', 'PB', 'EB', 'ZB', 'YB'];
    final i = (log(this) / log(1048)).floor();
    return ((this / pow(1048, i)).toStringAsFixed(decimals)) + suffixes[i];
  }
}

Color withOpacity(Color color, double opacity) {
  return color.withAlpha((opacity * 255).round());
}

bool isMalayLocale(BuildContext context) {
  final locale = Localizations.localeOf(context).languageCode;
  return locale == 'ms';
}

class MyrAmountFormat {
  static const int decimalPlace = DecimalPlaces.min;
  static const bool removeTrailingZeros = false;
  static const bool roundup = false;
}
