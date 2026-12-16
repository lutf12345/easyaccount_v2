// import 'package:dropdown_button2/dropdown_button2.dart';
// import 'package:flutter/material.dart';
// import 'package:upsi_accounting/app/utils/app_sizer.dart';
// import 'package:upsi_accounting/app/utils/constant.dart';
// import 'package:upsi_accounting/app/utils/util.dart';
// import 'package:upsi_accounting/app/view/widgets/field_label.dart';
// import 'package:upsi_accounting/l10n/l10n.dart';

// enum CustomDropDownType {
//   regular, // Type 1: Regular dropdown
//   bottomSheetSingle, // Type 2: Bottom sheet single selection
//   bottomSheetMulti, // Type 3: Bottom sheet multi selection
// }

// enum CustomDropDownStyle {
//   normal,
//   typeOne,
// }

// class CustomDropDown extends StatefulWidget {
//   const CustomDropDown(
//     this.items, {
//     super.key,
//     this.label,
//     this.searchHint,
//     this.isRequired = true,
//     this.isSearchable,
//     this.onChanged,
//     this.validator,
//     this.initialValue,
//     this.dropDownHint,
//     this.suggestionListLength = 5,
//     this.type = CustomDropDownType.regular,
//     this.onMultiChanged,
//     this.initialSelectedValues,
//     this.optionsTitle,
//     this.infoDialog,
//     this.style = CustomDropDownStyle.normal,
//   });
//   final String? label;
//   final String? searchHint;
//   final bool? isRequired;
//   final bool? isSearchable;
//   final List<DropDownModel> items;
//   final void Function(DropDownModel?)? onChanged;
//   final String? Function(DropDownModel?)? validator;
//   final DropDownModel? initialValue;
//   final String? dropDownHint;
//   final int suggestionListLength;
//   final CustomDropDownType type;
//   final void Function(List<DropDownModel>)? onMultiChanged;
//   final List<DropDownModel>? initialSelectedValues;
//   final String? optionsTitle;
//   final Map<String, String>? infoDialog;
//   final CustomDropDownStyle style;

//   @override
//   State<CustomDropDown> createState() => _CustomDropDownState();
// }

// class _CustomDropDownState extends State<CustomDropDown> {
//   final TextEditingController _textEditingController = TextEditingController();
//   DropDownModel? _selectedValue;
//   List<DropDownModel> _selectedValues = [];
//   bool? _isMenuOpened;

//   String? defaultValidator(DropDownModel? value) {
//     if (value == null) {
//       return S.current.textFieldIsRequired(
//         widget.label ?? '',
//       );
//     }
//     return null;
//   }

//   BorderSide getBorderSide(ThemeData theme) {
//     return const BorderSide(
//       color: CustomColors.borderDefault,
//     );
//   }

//   Color getSelectedItemTextColor(DropDownModel currentItem, ThemeData theme) {
//     if (_selectedValue?.id == null) {
//       return Colors.black;
//     }

//     if (_selectedValue!.id == currentItem.id) {
//       return theme.primaryColor;
//     }

//     return Colors.black;
//   }

//   void setDropDownInitialValue() {
//     if (widget.items.isNotEmpty && _selectedValue == null) {
//       setState(() {
//         _selectedValue = widget.items[0];
//       });
//     }
//   }

//   void onMenuItemSelected(DropDownModel? item) {
//     setState(() {
//       _selectedValue = item;
//     });
//     widget.onChanged?.call(item);
//   }

//   void onMenuStateChange(bool isOpened) {
//     _textEditingController.clear();
//     setState(() {});
//   }

//   Widget buildMenuItemText(DropDownModel item, ThemeData theme) {
//     if (widget.type == CustomDropDownType.regular &&
//         widget.style == CustomDropDownStyle.typeOne) {
//       return Text(
//         item.name ?? '-',
//         style: theme.textTheme.labelLarge?.copyWith(
//           color: getSelectedItemTextColor(item, theme),
//           fontWeight: item.name == _selectedValue?.name
//               ? FontWeight.bold
//               : FontWeight.normal,
//         ),
//         overflow: TextOverflow.ellipsis,
//       );
//     }

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           item.name ?? '-',
//           style: theme.textTheme.labelLarge?.copyWith(
//             color: getSelectedItemTextColor(item, theme),
//             fontWeight: item.name == _selectedValue?.name
//                 ? FontWeight.bold
//                 : FontWeight.normal,
//           ),
//           overflow: TextOverflow.ellipsis,
//         ),
//       ],
//     );
//   }

//   EdgeInsetsGeometry dropdownStyleDataPadding() {
//     if (widget.type == CustomDropDownType.regular &&
//         widget.style == CustomDropDownStyle.typeOne) {
//       return const EdgeInsets.symmetric(horizontal: 2, vertical: 4);
//     }
//     return const EdgeInsets.symmetric(horizontal: 2, vertical: 12);
//   }

//   DropdownMenuItem<DropDownModel> buildMenuItem(
//       DropDownModel item, ThemeData theme,
//       {bool isFirstItem = false}) {
//     return DropdownMenuItem<DropDownModel>(
//       value: item,
//       child: buildMenuItemText(item, theme),
//     );
//   }

//   Widget buildSelectedItem(ThemeData theme) {
//     return Container(
//       alignment: AlignmentDirectional.centerStart,
//       child: Text(
//         _selectedValue?.name ?? '-',
//         style: theme.textTheme.labelLarge,
//         overflow: TextOverflow.ellipsis,
//       ),
//     );
//   }

//   Widget buildSearchHeader() {
//     return Column(
//       children: [
//         Container(
//           height: AppSizer.sp56,
//           padding: EdgeInsets.only(
//             top: AppSizer.sp12,
//             bottom: 0,
//             right: AppSizer.sp16,
//             left: AppSizer.sp16,
//           ),
//           child: TextFormField(
//             expands: true,
//             maxLines: null,
//             cursorColor: CustomColors.activeBlue,
//             cursorHeight: AppSizer.sp16,
//             style: Theme.of(context).textTheme.labelLarge,
//             controller: _textEditingController,
//             decoration: InputDecoration(
//               isDense: true,
//               contentPadding: EdgeInsets.fromLTRB(
//                 AppSizer.sp2,
//                 AppSizer.sp12,
//                 AppSizer.sp2,
//                 AppSizer.sp10,
//               ),
//               hintText: widget.searchHint ?? S.current.search,
//               hintStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
//                     color: CustomColors.textSecondary,
//                   ),
//               border: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(8),
//               ),
//               focusedBorder: OutlineInputBorder(
//                 borderRadius: BorderRadius.circular(8),
//                 borderSide: const BorderSide(
//                   width: 2,
//                   color: CustomColors.activeBlue,
//                 ),
//               ),
//               prefixIcon: const Icon(
//                 Icons.search,
//                 color: Colors.grey,
//               ),
//               prefixIconConstraints: BoxConstraints(
//                 minWidth: AppSizer.sp40,
//                 minHeight: AppSizer.sp40,
//               ),
//             ),
//           ),
//         ),
//         SizedBox(height: AppSizer.sp12),
//         const Divider(
//           color: CustomColors.grey30,
//           height: 1,
//           thickness: 1,
//         ),
//       ],
//     );
//   }

//   @override
//   void initState() {
//     super.initState();
//     _selectedValue = widget.initialValue;
//     _selectedValues = widget.initialSelectedValues ?? [];
//   }

//   @override
//   void dispose() {
//     _textEditingController.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         widget.infoDialog == null
//             ? FieldLabel(
//                 widget.label ?? '-',
//                 isRequired: widget.isRequired,
//               )
//             : Row(
//                 children: [
//                   FieldLabel(
//                     widget.label ?? '-',
//                     isRequired: widget.isRequired,
//                   ),
//                   SizedBox(width: AppSizer.sp8),
//                   GestureDetector(
//                     child: Icon(
//                       Icons.chevron_right,
//                       size: AppSizer.sp24,
//                       color: CustomColors.iconsGrey,
//                     ),
//                     onTap: () {
//                       WidgetUtil.showInfoBottomSheet(
//                         buildContext: context,
//                         title: widget.infoDialog?['title'] ?? '',
//                         description: widget.infoDialog?['description'] ?? '',
//                       );
//                     },
//                   ),
//                 ],
//               ),
//         const SizedBox(height: 8),
//         widget.type == CustomDropDownType.regular
//             ? _buildRegularDropdown(theme)
//             : _buildBottomSheetDropdown(theme),
//         const SizedBox(height: 16),
//       ],
//     );
//   }

//   Widget _buildRegularDropdown(ThemeData theme) {
//     return DropdownButtonHideUnderline(
//       child: DropdownButtonFormField2<DropDownModel>(
//         key: widget.key,
//         decoration: InputDecoration(
//           fillColor: Colors.white,
//           filled: true,
//           isDense: true,
//           contentPadding: EdgeInsets.zero,
//           enabledBorder: OutlineInputBorder(
//             borderRadius: BorderRadius.circular(8),
//             borderSide: getBorderSide(theme),
//           ),
//         ),
//         isExpanded: true,
//         hint: Row(
//           children: [
//             Expanded(
//               child: Text(
//                 S.current.chooseOne,
//                 style: theme.textTheme.bodySmall
//                     ?.copyWith(color: CustomColors.grey50),
//                 overflow: TextOverflow.ellipsis,
//               ),
//             ),
//           ],
//         ),
//         items: widget.items
//             .map(
//               (item) => buildMenuItem(item, theme),
//             )
//             .toList(),
//         selectedItemBuilder: (context) => widget.items
//             .map(
//               (item) => buildSelectedItem(theme),
//             )
//             .toList(),
//         value: _selectedValue,
//         onChanged: onMenuItemSelected,
//         iconStyleData: IconStyleData(
//           icon: Image.asset('assets/images/icon_down_grey.png'),
//           iconSize: 14,
//         ),
//         onMenuStateChange: onMenuStateChange,
//         buttonStyleData: const ButtonStyleData(
//             height: 50, padding: EdgeInsets.only(right: 12), elevation: 0),
//         menuItemStyleData: MenuItemStyleData(
//           padding: const EdgeInsets.symmetric(horizontal: 12),
//           overlayColor: WidgetStateProperty.all(CustomColors.lilyWhite),
//         ),
//         dropdownStyleData: DropdownStyleData(
//           maxHeight: 200,
//           padding: dropdownStyleDataPadding(),
//           elevation: 0,
//           offset: const Offset(0, -6),
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(8),
//             border: Border.all(
//               width: 2,
//               color: CustomColors.grey30,
//             ),
//             color: Colors.white,
//           ),
//         ),
//         dropdownSearchData: widget.isSearchable ?? false
//             ? DropdownSearchData<DropDownModel>(
//                 searchController: _textEditingController,
//                 searchInnerWidgetHeight: 50,
//                 searchInnerWidget: buildSearchHeader(),
//                 searchMatchFn: (item, searchValue) {
//                   return item.value
//                       .toString()
//                       .toLowerCase()
//                       .contains(searchValue.toLowerCase());
//                 },
//               )
//             : null,
//         validator: widget.validator ?? defaultValidator,
//         style: theme.textTheme.bodySmall,
//       ),
//     );
//   }

//   Widget _buildBottomSheetDropdown(ThemeData theme) {
//     return GestureDetector(
//       onTap: _handleBottomSheetSelection,
//       child: Container(
//         height: 50,
//         padding: const EdgeInsets.only(right: 12, left: 12),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(8),
//           border: Border.all(
//             color: getBorderSide(theme).color,
//             width: getBorderSide(theme).width,
//           ),
//         ),
//         child: Row(
//           children: [
//             Expanded(
//               child: Text(
//                 _getDisplayText(),
//                 style: _getDisplayTextStyle(theme),
//                 overflow: TextOverflow.ellipsis,
//               ),
//             ),
//             RotatableSectionWidget(
//               child: Image.asset('assets/images/icon_down_grey.png'),
//               rotated: _isMenuOpened ?? false,
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   String _getDisplayText() {
//     if (widget.type == CustomDropDownType.bottomSheetMulti) {
//       if (_selectedValues.isEmpty) {
//         return widget.searchHint ?? S.current.chooseOne;
//       } else if (_selectedValues.length == 1) {
//         return _selectedValues.first.name ?? '';
//       } else {
//         final dayOrder = [
//           S.current.monday,
//           S.current.tuesday,
//           S.current.wednesday,
//           S.current.thursday,
//           S.current.friday,
//           S.current.saturday,
//           S.current.sunday
//         ];

//         final sortedDays =
//             _selectedValues.where((value) => value.name != null).toList()
//               ..sort((a, b) {
//                 final indexA = dayOrder.indexOf(a.name!);
//                 final indexB = dayOrder.indexOf(b.name!);
//                 return indexA.compareTo(indexB);
//               });

//         if (sortedDays.isEmpty) {
//           return '${_selectedValues.length} selected';
//         }

//         final dayNames = sortedDays.map((day) => day.name!).toList();
//         final joinedDays = dayNames.join(', ');

//         return joinedDays;
//       }
//     } else {
//       return _selectedValue?.name ?? widget.searchHint ?? S.current.chooseOne;
//     }
//   }

//   TextStyle? _getDisplayTextStyle(ThemeData theme) {
//     final hasSelection = widget.type == CustomDropDownType.bottomSheetMulti
//         ? _selectedValues.isNotEmpty
//         : _selectedValue != null;

//     return theme.textTheme.labelMedium?.copyWith(
//       color: hasSelection ? CustomColors.textDefault : CustomColors.grey50,
//     );
//   }

//   void _handleBottomSheetSelection() async {
//     setState(() {
//       _isMenuOpened = true;
//     });

//     if (widget.type == CustomDropDownType.bottomSheetSingle) {
//       final selected = await WidgetUtil.showSingleSelectionBottomSheet(
//         buildContext: context,
//         title: widget.optionsTitle ?? S.current.selectOptions,
//         options: widget.items,
//         selectedOption: _selectedValue,
//         bottomPadding: AppInsets.getPaddingBottomBySystemGestureInsets(
//           context,
//           small: 0,
//           large: AppSizer.sp24,
//         ),
//       );

//       setState(() {
//         _isMenuOpened = false;
//       });

//       if (selected != null) {
//         setState(() {
//           _selectedValue = selected;
//         });
//         widget.onChanged?.call(selected);
//       }
//     } else if (widget.type == CustomDropDownType.bottomSheetMulti) {
//       final selected = await WidgetUtil.showMultiSelectionBottomSheet(
//         buildContext: context,
//         title: widget.optionsTitle ?? S.current.selectOptions,
//         options: widget.items,
//         selectedOptions: _selectedValues,
//       );

//       setState(() {
//         _isMenuOpened = false;
//       });

//       if (selected != null) {
//         setState(() {
//           _selectedValues = selected;
//         });
//         widget.onMultiChanged?.call(selected);
//       }
//     }
//   }
// }
