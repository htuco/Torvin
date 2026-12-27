import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torvin_core/torvin_core.dart';

void main() {
  Future<GlobalKey<FormState>> pump(WidgetTester tester, {String? helper, String? forceErrorText}) async {
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Form(
          key: formKey,
          child: TorvinTextField(
            label: 'Email',
            hint: 'ime@domena.ba',
            helper: helper,
            controller: TextEditingController(),
            forceErrorText: forceErrorText,
            validator: Validators.required('Email je obavezan.'),
          ),
        ),
      ),
    ));
    return formKey;
  }

  testWidgets('labela stoji iznad polja, a ne u njemu', (tester) async {
    await pump(tester);

    final label = tester.getRect(find.text('Email'));
    final field = tester.getRect(find.byType(TextField));
    expect(label.bottom, lessThanOrEqualTo(field.top));
    expect(tester.widget<TextField>(find.byType(TextField)).decoration!.labelText, isNull);
    expect(find.text('ime@domena.ba'), findsOneWidget);
  });

  testWidgets('greška ide ispod polja s ikonom i zamjenjuje objašnjenje formata', (tester) async {
    final formKey = await pump(tester, helper: 'Do 256 znakova');
    expect(find.text('Do 256 znakova'), findsOneWidget);

    formKey.currentState!.validate();
    await tester.pump();

    expect(find.text('Email je obavezan.'), findsOneWidget);
    expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
    expect(find.text('Do 256 znakova'), findsNothing);
    expect(
      tester.getRect(find.text('Email je obavezan.')).top,
      greaterThan(tester.getRect(find.byType(TextField)).bottom),
    );
  });

  testWidgets('greška s backenda se prikazuje bez validacije forme', (tester) async {
    await pump(tester, forceErrorText: 'Email je već registrovan.');

    expect(find.text('Email je već registrovan.'), findsOneWidget);
  });

  testWidgets('validator čita tekst iz controllera i kad ga ekran sam upiše', (tester) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Form(
          key: formKey,
          child: TorvinTextField(
            label: 'Email',
            controller: controller,
            validator: Validators.required('Email je obavezan.'),
          ),
        ),
      ),
    ));

    controller.text = 'amra@domena.ba';
    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('tekst polja počinje 16 od ivice (DS), bez Materialovog razmaka za labelu u ivici', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: TorvinTextField(label: 'Ime', controller: TextEditingController(text: 'Amra'))),
    ));

    expect(tester.getRect(find.byType(EditableText)).left - tester.getRect(find.byType(TextField)).left, 16);
  });

  testWidgets('ikona lijevo stoji 16 od ivice, a tekst počinje 8 iza nje (1o)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinTextField(
          label: 'Pretraga',
          controller: TextEditingController(text: 'Selma'),
          prefix: const Icon(LucideIcons.search, size: AppConstants.iconSize),
        ),
      ),
    ));

    final field = tester.getRect(find.byType(TextField));
    expect(tester.getRect(find.byIcon(LucideIcons.search)).left - field.left, 16);
    expect(tester.getRect(find.byType(EditableText)).left - field.left, 16 + 18 + 8);
  });

  testWidgets('"(opciono)" je dio labele, tanji od nje (1k)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinTextField(label: 'Napomena', controller: TextEditingController(), optional: true),
      ),
    ));

    final label = tester.widget<RichText>(find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText() == 'Napomena (opciono)',
    ));
    // `Text.rich` stavi stil labele na spoljni span, a naš span (labela i "(opciono)") je u njemu
    final outer = label.text as TextSpan;
    final optional = (outer.children!.single as TextSpan).children!.single as TextSpan;
    expect(outer.style!.fontWeight, FontWeight.w500);
    expect(optional.style!.fontWeight, FontWeight.w400);
  });

  testWidgets('višeredno polje je visoko najmanje 72 i raste s tekstom', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TorvinTextField(label: 'Obrazloženje', controller: TextEditingController(), minLines: 2, maxLines: 5),
      ),
    ));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.minLines, 2);
    expect(field.maxLines, 5);
    // Najmanje 72 (1q), a ne 48 kao jednoredno polje iz teme
    expect(tester.getSize(find.byType(TextField)).height, 72);

    await tester.enterText(find.byType(TextField), 'prvi\ndrugi\ntreći\nčetvrti');
    await tester.pump();
    expect(tester.getSize(find.byType(TextField)).height, greaterThan(72));
  });

  testWidgets('onemogućeno polje ima sekundarni tekst (DS), a omogućeno primarni', (tester) async {
    Future<Color?> colorOf({required bool enabled}) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: TorvinTextField(
            label: 'Primalac',
            controller: TextEditingController(text: 'Marko Petrović'),
            enabled: enabled,
          ),
        ),
      ));
      return tester.widget<TextField>(find.byType(TextField)).style?.color;
    }

    final scheme = AppTheme.lightTheme.colorScheme;
    expect(await colorOf(enabled: false), scheme.onSurfaceVariant);
    expect(await colorOf(enabled: true), isNot(scheme.onSurfaceVariant));
  });
}
