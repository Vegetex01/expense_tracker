import 'package:flutter/material.dart';
import 'main.dart';
import 'statement.dart';

/// Lets the user check transactions before they are saved.
class ImportScreen extends StatefulWidget {
  const ImportScreen(this.found, {super.key});
  final List<Txn> found;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  late final spending = widget.found.where((t) => !t.isSavings).toList();
  late final picked = spending.toSet();

  int sum(Iterable<Txn> list) => list.fold(0, (a, t) => a + t.kobo);

  @override
  Widget build(BuildContext context) {
    final skipped = widget.found.where((t) => t.isSavings);
    return Scaffold(
      appBar: AppBar(title: const Text('Check transactions')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('${spending.length} debits: ${naira(sum(spending))}\n'
              'Savings moves skipped: ${skipped.length} (${naira(sum(skipped))})'),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: spending.length,
            itemBuilder: (_, i) {
              final t = spending[i];
              return CheckboxListTile(
                value: picked.contains(t),
                onChanged: (v) => setState(() => v! ? picked.add(t) : picked.remove(t)),
                title: Text(t.description),
                subtitle: Text(
                    '${t.date.day}/${t.date.month}/${t.date.year} · ${t.category} · ${naira(t.kobo)}'),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FilledButton(
              onPressed: () => Navigator.pop(context, [
                for (final t in spending)
                  if (picked.contains(t)) Expense(t.description, t.kobo, t.category, t.date),
              ]),
              child: Text('Import ${picked.length}'),
            ),
          ),
        ),
      ]),
    );
  }
}
