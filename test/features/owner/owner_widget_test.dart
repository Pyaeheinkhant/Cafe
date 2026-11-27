import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cafe_ordering_app/features/owner/presentation/owner_page.dart';

Future<void> _save(Map<String, dynamic> values) =>
    Future<void>.delayed(const Duration(milliseconds: 500));

void main() {
  Widget editor(Map<String, dynamic> data) => MaterialApp(
    home: Scaffold(body: MenuEditor(itemId: 'latte', onSave: _save, data: data,
      cafeId: 'cafe1', vendors: const [], ownerId: 'owner')));

  testWidgets('save closes a focused menu dialog safely', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(onPressed: () => showDialog<void>(
        context: context, builder: (_) => MenuEditor(itemId: 'latte', onSave: _save,
          data: const {'name': 'Latte', 'category': 'Coffee', 'price': 12, 'cost': 4.2},
          cafeId: 'cafe1', vendors: const [], ownerId: 'owner')),
        child: const Text('Add item'))))));
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextFormField, 'Latte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MenuEditor), findsNothing);
  });

  testWidgets('menu editor rejects missing fields before Firebase access', (tester) async {
    await tester.pumpWidget(editor({}));
    await tester.tap(find.text('Save item'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a category'), findsOneWidget);
    expect(find.text('Enter a number above zero'), findsNWidgets(2));
  });

  testWidgets('owner can apply target margin suggestion', (tester) async {
    await tester.pumpWidget(editor({'name': 'Latte', 'category': 'Coffee',
      'price': 10, 'cost': 4.2}));
    await tester.ensureVisible(find.text('Apply suggested price'));
    await tester.tap(find.text('Apply suggested price'));
    await tester.pump();
    expect(find.text('12.00'), findsOneWidget);
    expect(find.text('Margin: 65.0%'), findsOneWidget);
  });
}
