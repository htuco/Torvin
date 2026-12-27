import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../data/admin_news_repository.dart';
import '../../../shared/image_file.dart';
import 'time_field.dart';

/// Nova obavijest (`news` je `null`) ili izmjena postojeće. Slika je lijevo, a polja desno.
Future<DecisionOutcome> showNewsFormDialog(
  BuildContext context, {
  required NewsResponse? news,
  required Future<void> Function(NewsDraft draft) onSave,
}) => showDecisionDialog(
  context,
  maxWidth: AppConstants.newsDialogMaxWidth,
  (outcome) => _NewsFormDialog(news: news, onSave: onSave, outcome: outcome),
);

/// Potvrda brisanja (upute §6).
Future<DecisionOutcome> showDeleteNewsDialog(
  BuildContext context, {
  required NewsResponse news,
  required Future<void> Function() onDelete,
}) => showDecisionDialog(context, (outcome) => _DeleteNewsDialog(news: news, onDelete: onDelete, outcome: outcome));

class _NewsFormDialog extends ConsumerStatefulWidget {
  const _NewsFormDialog({required this.news, required this.onSave, required this.outcome});

  /// Granice iz `NewsRequest` i `NewsService` na backendu.
  static const int titleMaxLength = 150;
  static const int contentMaxLength = 4000;
  static const int maxPublishDaysAhead = 365;

  final NewsResponse? news;
  final Future<void> Function(NewsDraft draft) onSave;
  final DecisionTracker outcome;

  @override
  ConsumerState<_NewsFormDialog> createState() => _NewsFormDialogState();
}

class _NewsFormDialogState extends ConsumerState<_NewsFormDialog> with ApiFormState, DecisionState, UnsavedInput {
  late final _title = TextEditingController(text: widget.news?.title);
  late final _content = TextEditingController(text: widget.news?.content);

  ImageFile? _image;

  /// Izabran fajl nije upotrebljiv. Ranija slika tada ostaje.
  String? _pickError;

  late bool _scheduled = _scheduledAt != null;
  late DateTime? _date = switch (_scheduledAt) {
    final at? => DateUtils.dateOnly(at),
    null => null,
  };
  late TimeOfDay? _time = switch (_scheduledAt) {
    final at? => TimeOfDay.fromDateTime(at),
    null => null,
  };

  /// Lokalni termin zakazane obavijesti koja se uređuje, inače `null`.
  DateTime? get _scheduledAt => switch (_news) {
    final news? when !_publishTimePassed => news.publishedAt.toLocal(),
    _ => null,
  };

  NewsResponse? get _news => widget.news;

  /// Objavljenoj se datum ne mijenja, jer su je korisnici već vidjeli.
  late bool _published = _publishTimePassed;

  /// Zakazana postaje objavljena sama, kad joj dođe vrijeme, i dok je forma otvorena.
  bool get _publishTimePassed => switch (_news) {
    final news? => !news.publishedAt.isAfter(DateTime.now()),
    null => false,
  };

  /// Lokalni termin objave, ili `null` dok nije izabran cijeli.
  DateTime? get _publishAt => switch ((_date, _time)) {
    (final date?, final time?) => DateTime(date.year, date.month, date.day, time.hour, time.minute),
    _ => null,
  };

  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    clearServerError('');
    try {
      final image = await ref.read(imageFilePickerProvider).pick();
      if (image != null && mounted) {
        setState(() {
          _image = image;
          _pickError = null;
        });
      }
    } on ImageFileException catch (error) {
      _failPick(error.message);
    } on Exception {
      _failPick('Slika nije učitana. Provjerite da imate pristup fajlu.');
    }
  }

  void _failPick(String message) {
    if (mounted) {
      setState(() => _pickError = message);
    }
  }

  void _save() {
    // Termin je prošao dok je forma bila otvorena: prvo se pokaže da je datum zaključan, a sačuva se sljedećim klikom
    if (_published != _publishTimePassed) {
      setState(() => _published = true);
      return;
    }
    decide(
      () => widget.onSave((
        title: _title.text.trim(),
        content: _content.text.trim(),
        publishedAt: _scheduled && !_published ? _publishAt : null,
        image: _image,
      )),
    );
  }

  String get _confirmLabel => switch (_news) {
    _ when _published => 'Sačuvaj',
    null when _scheduled => 'Zakaži',
    _ when _scheduled => 'Sačuvaj',
    _ => 'Objavi',
  };

  @override
  Object get input => (_title.text, _content.text, _image, _scheduled, _date, _time);

  @override
  Widget build(BuildContext context) => guardInput(_form(context));

  Widget _form(BuildContext context) {
    return TorvinDialog(
      icon: LucideIcons.newspaper,
      title: _news == null ? 'Nova obavijest' : 'Uredi obavijest',
      confirmLabel: confirmLabel(_confirmLabel),
      confirmIcon: confirmIcon,
      onConfirm: _save,
      busy: busy,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: AppConstants.newsFormImageWidth, child: _imageField()),
                const SizedBox(width: AppConstants.spacingLG),
                Expanded(child: _textFields()),
              ],
            ),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(title: 'Obavijest nije sačuvana.', message: failure.message),
            ],
          ],
        ),
      ),
    );
  }

  Widget _imageField() => FormField<ImageFile>(
    validator: (_) => _image == null && _news == null ? _pickError ?? 'Slika je obavezna.' : null,
    forceErrorText: serverError('image'),
    builder: (field) {
      final image = _image;
      final news = _news;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Slika', style: FieldNote.labelStyle(Theme.of(context))),
          const SizedBox(height: AppConstants.spacingSM),
          if (image == null && news != null)
            NewsImage(news.imageUrl, height: AppConstants.newsFormImageHeight)
          else
            NewsImageFrame(bytes: image?.bytes, icon: LucideIcons.image, height: AppConstants.newsFormImageHeight),
          const SizedBox(height: AppConstants.spacingSM),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    await _pickImage();
                    if (field.mounted && field.hasError) {
                      field.validate();
                    }
                  },
            icon: const Icon(LucideIcons.imageUp, size: AppConstants.detailsActionIconSize),
            label: Text(image == null && news == null ? 'Izaberi sliku' : 'Promijeni sliku'),
          ),
          FieldNote(error: field.errorText ?? _pickError, helper: 'JPEG, PNG ili WebP.'),
        ],
      );
    },
  );

  Widget _textFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TorvinTextField(
        controller: _title,
        label: 'Naslov',
        hint: 'npr. Planirano održavanje',
        textCapitalization: TextCapitalization.sentences,
        validator: Validators.combine([
          Validators.required('Naslov je obavezan.'),
          Validators.trimmedMaxLength(
            _NewsFormDialog.titleMaxLength,
            'Naslov može imati najviše ${_NewsFormDialog.titleMaxLength} znakova.',
          ),
        ]),
        forceErrorText: serverError('title'),
        onChanged: clearServerError,
      ),
      const SizedBox(height: AppConstants.spacingMD),
      TorvinTextField(
        controller: _content,
        label: 'Tekst',
        hint: 'npr. U nedjelju od 2 do 4 sata aplikacija neće biti dostupna.',
        helper: 'Najviše ${_NewsFormDialog.contentMaxLength} znakova.',
        minLines: 5,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        validator: Validators.combine([
          Validators.required('Tekst je obavezan.'),
          Validators.trimmedMaxLength(
            _NewsFormDialog.contentMaxLength,
            'Tekst može imati najviše ${_NewsFormDialog.contentMaxLength} znakova.',
          ),
        ]),
        forceErrorText: serverError('content'),
        onChanged: clearServerError,
      ),
      const SizedBox(height: AppConstants.spacingMD),
      Text('Objava', style: FieldNote.labelStyle(Theme.of(context))),
      const SizedBox(height: AppConstants.spacingSM),
      if (_published) ...[
        Text(DateFormatter.dateTime(_news!.publishedAt), style: Theme.of(context).textTheme.bodyMedium),
        const FieldNote(helper: 'Datum objave se ne mijenja kad je obavijest već objavljena.'),
      ] else ...[
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedToggle<bool>(
            values: const [false, true],
            label: (scheduled) => scheduled ? 'Zakaži' : 'Objavi odmah',
            selected: _scheduled,
            onSelected: busy
                ? null
                : (scheduled) {
                    clearServerError('');
                    setState(() => _scheduled = scheduled);
                  },
          ),
        ),
        if (_scheduled) ...[const SizedBox(height: AppConstants.spacingMD), _scheduleFields()],
      ],
    ],
  );

  Widget _scheduleFields() {
    final today = DateUtils.dateOnly(DateTime.now());
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DateField(
            label: 'Datum objave',
            // Kalendar otvoren tokom slanja bi se zatvorio umjesto forme
            enabled: !busy,
            firstDate: today,
            lastDate: DateUtils.addDaysToDate(today, _NewsFormDialog.maxPublishDaysAhead),
            initialValue: _date,
            validator: (date) => date == null ? 'Datum objave je obavezan.' : null,
            forceErrorText: serverError('publishedAt'),
            onChanged: (date) {
              _date = date;
              clearServerError('');
            },
          ),
        ),
        const SizedBox(width: AppConstants.spacingRow),
        Expanded(
          child: TimeField(
            label: 'Vrijeme objave',
            enabled: !busy,
            initialValue: _time,
            validator: (time) {
              if (time == null) {
                return 'Vrijeme objave je obavezno.';
              }
              final publishAt = _publishAt;
              return publishAt != null && !publishAt.isAfter(DateTime.now())
                  ? 'Vrijeme objave mora biti u budućnosti.'
                  : null;
            },
            onChanged: (time) {
              _time = time;
              clearServerError('');
            },
          ),
        ),
      ],
    );
  }
}

class _DeleteNewsDialog extends StatefulWidget {
  const _DeleteNewsDialog({required this.news, required this.onDelete, required this.outcome});

  final NewsResponse news;
  final Future<void> Function() onDelete;
  final DecisionTracker outcome;

  @override
  State<_DeleteNewsDialog> createState() => _DeleteNewsDialogState();
}

class _DeleteNewsDialogState extends State<_DeleteNewsDialog> with ApiFormState, DecisionState {
  @override
  DecisionTracker get outcome => widget.outcome;

  @override
  Widget build(BuildContext context) {
    // Brisanje nema polja, a forma je tu zbog zajedničkog toka slanja
    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: LucideIcons.trash2,
        destructive: true,
        title: 'Obrisati obavijest?',
        message: widget.news.isPublished
            ? '„${widget.news.title}“ više neće biti vidljiva korisnicima. Brisanje se ne može poništiti.'
            : '„${widget.news.title}“ neće biti objavljena. Brisanje se ne može poništiti.',
        confirmLabel: confirmLabel('Obriši'),
        confirmIcon: confirmIcon,
        onConfirm: () => decide(widget.onDelete),
        busy: busy,
        child: switch (failure) {
          final failure? => DialogServerError(title: 'Brisanje nije uspjelo.', message: failure.message),
          null => null,
        },
      ),
    );
  }
}
