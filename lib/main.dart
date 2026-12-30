import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'import_screen.dart';
import 'statement.dart';

const categories = {
  'Food': Colors.orange,
  'Transport': Colors.blue,
  'Data & airtime': Colors.purple,
  'School': Colors.green,
  'Other': Colors.grey,
};

class Expense {
  Expense(this.title, this.kobo, this.category, this.date);
  final String title;
  final int kobo;
  final String category;
  final DateTime date;

  Map<String, dynamic> toJson() =>
      {'title': title, 'kobo': kobo, 'category': category, 'date': date.toIso8601String()};

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
      j['title'] as String, j['kobo'] as int, j['category'] as String,
      DateTime.parse(j['date'] as String));
}

const monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// One number per calendar month, so months sort across years.
int monthKey(DateTime d) => d.year * 12 + d.month - 1;

String monthLabel(int key) => '${monthNames[key % 12]} ${key ~/ 12}';

String naira(int kobo) => '₦${(kobo / 100).toStringAsFixed(2)}';

void main() => runApp(const ExpenseApp());

class ExpenseApp extends StatelessWidget {
  const ExpenseApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Expense Tracker',
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
        home: const HomeScreen(),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  SharedPreferences? prefs;
  List<Expense> items = [];
  int? month; // null shows all months

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = p;
      items = [
        for (final e in jsonDecode(p.getString('expenses') ?? '[]') as List)
          Expense.fromJson(e as Map<String, dynamic>),
      ];
    });
  }

  void update(List<Expense> next) {
    setState(() {
      // Show everything after adding, so new entries are not hidden.
      if (next.length > items.length) month = null;
      items = next;
    });
    prefs!.setString('expenses', jsonEncode([for (final e in next) e.toJson()]));
  }

  Future<void> add() async {
    var title = '', amount = '', category = categories.keys.first;
    String? error;
    final expense = await showDialog<Expense>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Add expense'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  decoration: const InputDecoration(labelText: 'What did you buy?'),
                  onChanged: (v) => title = v.trim()),
              TextField(
                  decoration: InputDecoration(labelText: 'Amount (₦)', errorText: error),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (v) => amount = v.replaceAll(',', '').trim()),
              DropdownButton<String>(
                value: category,
                isExpanded: true,
                items: [
                  for (final c in categories.keys) DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setLocal(() => category = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final value = double.tryParse(amount);
                if (title.isEmpty || value == null || !value.isFinite || value <= 0) {
                  setLocal(() => error = 'Enter a name and an amount above zero');
                } else {
                  Navigator.pop(context,
                      Expense(title, (value * 100).round(), category, DateTime.now()));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (expense != null) update([expense, ...items]);
  }

  Future<void> importStatement() async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.showSnackBar(SnackBar(content: Text(text)));
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf']),
    ]);
    if (file == null) return;
    say('Reading statement. A long one can take a while.');
    List<Txn> found;
    try {
      final bytes = await file.readAsBytes();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      found = readStatement(bytes);
    } catch (e) {
      debugPrint('Import failed: $e');
      say('Could not read this PDF. Password-protected files are not supported yet.');
      return;
    }
    if (!mounted) return;
    if (found.isEmpty) {
      say('No debit transactions found. Is this an OPay statement?');
      return;
    }
    final chosen = await Navigator.push<List<Expense>>(
        context, MaterialPageRoute(builder: (_) => ImportScreen(found)));
    if (chosen == null) return;
    String key(Expense e) => '${e.date.toIso8601String()}|${e.kobo}|${e.title}';
    final saved = items.map(key).toSet();
    final fresh = chosen.where((e) => !saved.contains(key(e))).toList();
    update([...items, ...fresh]..sort((a, b) => b.date.compareTo(a.date)));
    say('Imported ${fresh.length}, skipped ${chosen.length - fresh.length} already saved.');
  }

  @override
  Widget build(BuildContext context) {
    final months = {for (final e in items) monthKey(e.date)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final selected = months.contains(month) ? month : null;
    final shown = selected == null
        ? items
        : items.where((e) => monthKey(e.date) == selected).toList();
    final totals = <String, int>{};
    for (final e in shown) {
      totals[e.category] = (totals[e.category] ?? 0) + e.kobo;
    }
    final total = totals.values.fold(0, (a, b) => a + b);

    return Scaffold(
      appBar: AppBar(title: const Text('Expense Tracker'), actions: [
        TextButton(
            onPressed: prefs == null ? null : importStatement,
            child: const Text('Import statement')),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: prefs == null ? null : add,
          icon: const Icon(Icons.add),
          label: const Text('Add expense')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        if (items.isNotEmpty)
          DropdownButton<int?>(
            value: selected,
            isExpanded: true,
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('All months')),
              for (final m in months)
                DropdownMenuItem<int?>(value: m, child: Text(monthLabel(m))),
            ],
            onChanged: (v) => setState(() => month = v),
          ),
        Text('Total spent: ${naira(total)}',
            style: Theme.of(context).textTheme.headlineSmall),
        if (items.isEmpty) const Text('No expenses yet.'),
        if (items.isNotEmpty)
          SizedBox(
            height: 200,
            child: PieChart(PieChartData(sections: [
              for (final t in totals.entries)
                PieChartSectionData(
                    value: t.value.toDouble(), color: categories[t.key], title: ''),
            ])),
          ),
        for (final t in totals.entries)
          ListTile(
            dense: true,
            leading: Icon(Icons.circle, color: categories[t.key]),
            title: Text(t.key),
            trailing: Text(naira(t.value)),
          ),
        const Divider(),
        for (final e in shown)
          ListTile(
            title: Text(e.title),
            subtitle: Text(
                '${e.category} · ${e.date.day}/${e.date.month}/${e.date.year} · ${naira(e.kobo)}'),
            trailing: IconButton(
              tooltip: 'Delete expense',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => update([...items]..remove(e)),
            ),
          ),
      ]),
    );
  }
}
