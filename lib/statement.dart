import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class Word {
  const Word(this.text, this.left, this.right, this.y);
  final String text;
  final double left, right, y;
}

class Txn {
  const Txn(this.date, this.description, this.kobo);
  final DateTime date;
  final String description;
  final int kobo;

  /// Moves to and from OPay savings are not spending.
  bool get isSavings => description.toLowerCase().contains('owealth');

  String get category {
    final d = description.toLowerCase();
    bool has(String p) => RegExp('\\b($p)\\b').hasMatch(d);
    if (has('airtime|data|mtn|airtel|glo|9mobile')) return 'Data & airtime';
    if (has('food|foods|eatery|restaurant')) return 'Food';
    if (has('bolt|uber|transport|fare')) return 'Transport';
    if (has('school|fees|tuition')) return 'School';
    return 'Other';
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
final _time = RegExp(r'^\d{2}:\d{2}:\d{2}$');
final _money = RegExp(r'^(--|[\d,]+\.\d{2})$');

/// Reads the debit rows from one page of an OPay statement.
List<Txn> parsePage(List<Word> words) {
  final anchors = words.where((w) => _time.hasMatch(w.text)).toList();
  final rows = {for (final a in anchors) a: <Word>[]};
  for (final w in words) {
    Word? near;
    for (final a in anchors) {
      if (near == null || (a.y - w.y).abs() < (near.y - w.y).abs()) near = a;
    }
    if (near != null && (near.y - w.y).abs() < 14) rows[near]!.add(w);
  }

  final found = <Txn>[];
  for (final a in anchors) {
    final row = rows[a]!;
    final line = row.where((w) => (w.y - a.y).abs() < 4).toList()
      ..sort((x, y) => x.left.compareTo(y.left));
    final date = RegExp(r'(\d{2}) (\w{3}) (\d{4})').firstMatch(line.map((w) => w.text).join(' '));
    final amounts = line.where((w) => _money.hasMatch(w.text)).toList();
    final years = line.where((w) => RegExp(r'^20\d\d$').hasMatch(w.text)).toList();
    if (date == null || amounts.length < 3 || years.length < 2) continue;

    final debit = double.tryParse(amounts.first.text.replaceAll(',', ''));
    final month = _months.indexOf(date[2]!) + 1;
    if (debit == null || debit <= 0 || month == 0) continue;

    final middle = row
        .where((w) => w.left >= years[1].right && w.right < amounts.first.left)
        .toList()
      ..sort((x, y) =>
          (x.y - y.y).abs() < 4 ? x.left.compareTo(y.left) : x.y.compareTo(y.y));
    final t = a.text.split(':').map(int.parse).toList();
    found.add(Txn(
      DateTime(int.parse(date[3]!), month, int.parse(date[1]!), t[0], t[1], t[2]),
      middle.map((w) => w.text).join(' '),
      (debit * 100).round(),
    ));
  }
  return found;
}

/// The statement is read on the device and is not uploaded.
List<Txn> readStatement(Uint8List bytes) {
  final doc = PdfDocument(inputBytes: bytes);
  try {
    final extractor = PdfTextExtractor(doc);
    return [
      for (var i = 0; i < doc.pages.count; i++)
        ...parsePage([
          for (final line in extractor.extractTextLines(startPageIndex: i, endPageIndex: i))
            for (final w in line.wordCollection)
              if (w.text.trim().isNotEmpty)
                Word(w.text.trim(), w.bounds.left, w.bounds.right,
                    (w.bounds.top + w.bounds.bottom) / 2),
        ]),
    ];
  } finally {
    doc.dispose();
  }
}
