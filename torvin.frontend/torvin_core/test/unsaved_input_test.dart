import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

class _FormDialog extends StatefulWidget {
  const _FormDialog(this.save);

  final Future<void> Function() save;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> with ApiFormState, UnsavedInput {
  final _name = TextEditingController(text: 'Staro');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Object get input => (_name.text,);

  @override
  Widget build(BuildContext context) => guardInput(
    TorvinDialog(
      icon: LucideIcons.pencil,
      title: 'Forma',
      confirmLabel: 'Sačuvaj',
      busy: busy,
      onConfirm: () => submit(() async {
        await widget.save();
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      }),
      child: Form(
        key: formKey,
        child: TorvinTextField(controller: _name, label: 'Naziv', onChanged: clearServerError),
      ),
    ),
  );
}

void main() {
  Future<void> open(WidgetTester tester, {Future<void> Function()? save}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showTorvinDialog<void>(context, builder: (_) => _FormDialog(save ?? () async {})),
              child: const Text('Otvori'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Otvori'));
    await tester.pumpAndSettle();
  }

  final question = find.text('Odbaciti izmjene?');

  testWidgets('nepromijenjena forma se zatvara bez pitanja, i kad je izmjena vraćena', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Novo');
    await tester.enterText(find.byType(TextField), 'Staro');
    await tester.pump();
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();

    expect(question, findsNothing);
    expect(find.text('Forma'), findsNothing);
  });

  testWidgets('X, klik van i Nazad pitaju, a unos ostaje dok se ne odbaci', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Novo');
    await tester.pump();
    for (final leave in [
      () => tester.tap(find.byTooltip('Zatvori')),
      () => tester.tapAt(const Offset(5, 5)),
      () => tester.binding.handlePopRoute(),
    ]) {
      await leave();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.tap(find.byTooltip('Zatvori').last);
      await tester.pumpAndSettle();
      expect(find.text('Novo'), findsOneWidget);
    }

    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odbaci'));
    await tester.pumpAndSettle();
    expect(find.text('Forma'), findsNothing);
  });

  testWidgets('dok snimanje traje forma se ne zatvara, a poslije snimanja ne pita', (tester) async {
    final saved = Completer<void>();
    await open(tester, save: () => saved.future);
    await tester.enterText(find.byType(TextField), 'Novo');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pump();
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(question, findsNothing);
    expect(find.text('Forma'), findsOneWidget);

    saved.complete();
    await tester.pumpAndSettle();
    expect(question, findsNothing);
    expect(find.text('Forma'), findsNothing);
  });
}
