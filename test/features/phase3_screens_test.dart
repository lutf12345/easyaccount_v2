import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/app/app.dart';
import 'package:eazy_accounting/app/data_providers.dart';
import 'package:eazy_accounting/features/inventory/domain/inventory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phase2_screens_test.dart' show pumpApp, signInAs, signOut, openSection, tapProduct;

/// End-to-end flows of Phase 3 through the real screens, on demo data.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(EazyAccountingApp)));

Future<Ingredient> ingredientNamed(WidgetTester tester, String name) async {
  final list = await containerOf(tester).read(inventoryServiceProvider).ingredients();
  return list.firstWhere((i) => i.name == name);
}

Future<void> openIngredient(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(const ValueKey('ingredient-search')), name);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('ingredient-$name')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('manager receives stock by the box and sees it in the history', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Inventory');

    expect(find.textContaining('Stock value RM'), findsOneWidget);
    final before = (await ingredientNamed(tester, 'Beef patty 100g')).stock.quantity;
    await openIngredient(tester, 'Beef patty 100g');

    await tester.tap(find.text('Stock in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('stock-quantity')), '2');
    await tester.enterText(find.byKey(const ValueKey('stock-cost')), '176.00');
    await tester.enterText(find.byKey(const ValueKey('stock-supplier')), 'Selayang Fresh Meats');
    await tester.pump();
    expect(find.text('= 80 pcs at RM 2.20 each'), findsOneWidget);
    await tester.tap(find.text('Record stock in'));
    await tester.pumpAndSettle();

    final after = (await ingredientNamed(tester, 'Beef patty 100g')).stock.quantity;
    expect(after - before, Decimal.fromInt(80));
    expect(find.text('Stock in'), findsWidgets);
    expect(find.textContaining('Selayang Fresh Meats'), findsOneWidget);
  });

  testWidgets('manager records waste and a stock count with reasons', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Inventory');
    await openIngredient(tester, 'Lettuce');

    await tester.tap(find.text('Waste'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('waste-quantity')), '250');
    await tester.tap(find.text('Record waste'));
    await tester.pump();
    expect(find.text('Give a reason.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('waste-reason')), 'Wilted');
    await tester.tap(find.text('Record waste'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wilted'), findsOneWidget);

    await tester.tap(find.text('Count'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('count-quantity')), '1500');
    await tester.enterText(find.byKey(const ValueKey('count-reason')), 'Weekly count');
    await tester.tap(find.text('Save count'));
    await tester.pumpAndSettle();
    expect((await ingredientNamed(tester, 'Lettuce')).stock.quantity, Decimal.fromInt(1500));
    expect(find.text('1,500 g'), findsWidgets);
  });

  testWidgets('manager adds an ingredient with a purchase unit', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Inventory');

    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('ingredient-name')), 'Jalapeño slices');
    await tester.enterText(find.byKey(const ValueKey('purchase-name')), 'jar (500 g)');
    await tester.enterText(find.byKey(const ValueKey('purchase-factor')), '500');
    await tester.enterText(find.byKey(const ValueKey('ingredient-min')), '200');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final added = await ingredientNamed(tester, 'Jalapeño slices');
    expect(added.purchaseUnit!.factor, Decimal.fromInt(500));
    await tester.enterText(find.byKey(const ValueKey('ingredient-search')), 'jalap');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ingredient-Jalapeño slices')), findsOneWidget);
  });

  testWidgets('recipe editor shows live cost and margin and saves a new version', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Manager');
    await openSection(tester, 'Products');

    // Classic Smash: 2.20 + 0.65 + 0.45 + 0.14 + 0.18 + 0.22 = RM 3.84 of RM 13.90.
    expect(find.textContaining('food cost 27.6%'), findsOneWidget);
    await tester.tap(find.byTooltip('Recipe for Classic Smash'));
    await tester.pumpAndSettle();
    expect(find.text('Cost RM 3.84 · food cost 27.6% · margin 72.4%'), findsOneWidget);

    // Double the patty.
    await tester.enterText(find.byKey(const ValueKey('recipe-qty-0')), '2');
    await tester.pump();
    expect(find.text('Cost RM 6.04 · food cost 43.5% · margin 56.5%'), findsOneWidget);
    await tester.tap(find.text('Save recipe'));
    await tester.pumpAndSettle();

    final c = containerOf(tester);
    final products = await c.read(productRepositoryProvider).products();
    final smash = products.firstWhere((p) => p.sku == 'BEEF-01');
    expect((await c.read(inventoryServiceProvider).activeRecipe(smash.id))!.version, 2);
    expect(find.textContaining('food cost 43.5%'), findsOneWidget);
  });

  testWidgets('a cashier sale takes the recipe out of stock; cashiers cannot open Inventory',
      (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Cashier');
    expect(find.descendant(of: find.byType(NavigationRail), matching: find.text('Inventory')),
        findsNothing);
    final before = (await ingredientNamed(tester, 'Beef patty 100g')).stock.quantity;
    await tapProduct(tester, 'BEEF-02', times: 2); // 2 patties each
    await tester.tap(find.byKey(const ValueKey('charge')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete sale'));
    await tester.pumpAndSettle();
    expect((await ingredientNamed(tester, 'Beef patty 100g')).stock.quantity, before - Decimal.fromInt(4));
  });

  testWidgets('dashboard shows stock alerts that link to Inventory', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'Owner');
    expect(find.text('Stock alerts'), findsOneWidget);
    expect(find.textContaining('Lettuce expires on'), findsOneWidget);
    await tester.ensureVisible(find.text('Open inventory'));
    await tester.tap(find.text('Open inventory'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ingredient-search')), findsOneWidget);
    await signOut(tester);
  });
}
