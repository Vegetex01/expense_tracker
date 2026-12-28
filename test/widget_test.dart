import 'package:expense_tracker/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('starts empty', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ExpenseApp());
    await tester.pumpAndSettle();
    expect(find.text('No expenses yet.'), findsOneWidget);
  });

  test('expense survives saving and loading', () {
    final e = Expense('Lunch', 150000, 'Food', DateTime(2026, 1, 2));
    expect(Expense.fromJson(e.toJson()).kobo, 150000);
    expect(naira(e.kobo), '₦1500.00');
  });
}
