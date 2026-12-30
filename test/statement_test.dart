import 'package:expense_tracker/statement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a debit row with a wrapped description', () {
    var x = 0.0;
    List<Word> words(String text, double y) =>
        [for (final t in text.split(' ')) Word(t, x += 10, x + 5, y)];
    final page = words('02 Jan 2026 13:05:30 02 Jan 2026', 100);
    final top = x;
    page.addAll(words('Airtime MTN', 95));
    page.addAll(words('150.00 -- 0.00', 100));
    expect(top, greaterThan(0));
    final t = parsePage(page).single;
    expect(t.kobo, 15000);
    expect(t.description, 'Airtime MTN');
    expect(t.category, 'Data & airtime');
  });
}
