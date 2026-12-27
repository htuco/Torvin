import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/decision_dialog.dart';
import '../../../shared/image_file.dart';
import '../data/my_photo.dart';

/// Slika prijavljenog administratora: izbor s diska, a postojeća se može ukloniti.
Future<void> showPhotoDialog(BuildContext context) async {
  var removed = false;
  final outcome = await showDecisionDialog(
    context,
    (outcome) => _PhotoDialog(outcome: outcome, onRemoved: () => removed = true),
  );
  if (outcome == DecisionOutcome.decided && context.mounted) {
    showTorvinSnackBar(context, removed ? 'Slika je uklonjena.' : 'Slika je promijenjena.');
  }
}

class _PhotoDialog extends ConsumerStatefulWidget {
  const _PhotoDialog({required this.outcome, required this.onRemoved});

  final DecisionTracker outcome;
  final VoidCallback onRemoved;

  @override
  ConsumerState<_PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends ConsumerState<_PhotoDialog> with ApiFormState, DecisionState {
  ImageFile? _image;

  /// Zadnji zahtjev je bio uklanjanje, za naslov greške.
  bool _removing = false;

  /// Fajl koji nije slika ili je prevelik, i potvrda bez izbora.
  String? _error;

  @override
  DecisionTracker get outcome => widget.outcome;

  Future<void> _pick() async {
    try {
      final image = await ref.read(imageFilePickerProvider).pick();
      if (image != null && mounted) {
        setState(() {
          _image = image;
          _error = null;
          apiError = null;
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
      setState(() => _error = message);
    }
  }

  void _save() {
    final image = _image;
    if (image == null) {
      setState(() => _error = 'Izaberite sliku.');
      return;
    }
    _removing = false;
    decide(() => ref.read(myPhotoProvider.notifier).set(image));
  }

  Future<void> _remove() async {
    final confirmed = await showConfirmDialog(
      context,
      icon: LucideIcons.trash2,
      title: 'Ukloniti sliku?',
      message: 'Umjesto slike će se prikazivati vaši inicijali.',
      confirmLabel: 'Ukloni sliku',
      destructive: true,
    );
    if (confirmed && mounted) {
      _sendRemove();
    }
  }

  void _sendRemove() {
    _removing = true;
    decide(() async {
      await ref.read(myPhotoProvider.notifier).remove();
      widget.onRemoved();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final session = ref.watch(authControllerProvider).value;
    // Isto kao veliki avatar bez slike
    final initials = Text(
      '${session?.firstName.characters.take(1) ?? ''}${session?.lastName.characters.take(1) ?? ''}'.toUpperCase(),
      style: theme.textTheme.titleLarge?.copyWith(
        fontSize: AppConstants.photoPreviewInitialsSize,
        fontWeight: FontWeight.w600,
        color: dark ? scheme.onSurface : scheme.onInverseSurface,
      ),
    );
    final photoKey = ref.watch(myPhotoProvider).value;
    final current = photoKey == null ? null : ref.watch(userPhotoProvider(photoKey)).value;
    final bytes = _image?.bytes ?? current;

    return Form(
      key: formKey,
      child: TorvinDialog(
        icon: LucideIcons.camera,
        title: 'Moja slika',
        message: 'Vidi se svuda uz vaše ime. JPEG, PNG ili WebP.',
        confirmLabel: confirmLabel('Sačuvaj sliku'),
        confirmIcon: confirmIcon,
        // "Pokušaj ponovo" ponavlja ono što nije uspjelo
        onConfirm: failure != null && _removing ? _sendRemove : _save,
        busy: busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: AppConstants.photoPreviewSize,
                height: AppConstants.photoPreviewSize,
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: dark ? scheme.outline : scheme.inverseSurface, shape: BoxShape.circle),
                child: bytes == null
                    ? initials
                    : Image.memory(
                        bytes,
                        width: AppConstants.photoPreviewSize,
                        height: AppConstants.photoPreviewSize,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => initials,
                      ),
              ),
            ),
            const SizedBox(height: AppConstants.spacingMD),
            OutlinedButton.icon(
              onPressed: busy ? null : _pick,
              icon: const Icon(LucideIcons.imageUp, size: AppConstants.detailsActionIconSize),
              label: Text(_image == null && photoKey == null ? 'Izaberi sliku' : 'Promijeni sliku'),
            ),
            if (photoKey != null)
              TextButton(
                onPressed: busy ? null : _remove,
                child: Text('Ukloni sliku', style: TextStyle(color: scheme.error)),
              ),
            FieldNote(error: _error ?? serverError('image')),
            if (failure case final failure?) ...[
              const SizedBox(height: AppConstants.spacingMD),
              DialogServerError(
                title: _removing ? 'Slika nije uklonjena.' : 'Slika nije sačuvana.',
                message: failure.message,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
