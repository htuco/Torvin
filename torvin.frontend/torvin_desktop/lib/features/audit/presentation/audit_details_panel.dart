import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/details_panel.dart';
import '../../cards/data/card_providers.dart';
import '../data/audit_labels.dart';
import '../data/audit_log_response.dart';

/// Detalji odabranog zapisa: ko, kada i zašto, pa tabela starih i novih vrijednosti.
class AuditDetailsPanel extends StatelessWidget {
  const AuditDetailsPanel({super.key, required this.log, required this.onClose});

  final AuditLogResponse log;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return PanelCard(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(icon: LucideIcons.scrollText, title: AuditLabels.action(log.action), onClose: onClose),
            PanelSection(
              title: 'Detalji',
              items: [
                if (log.isSystem)
                  InfoItem('Akter', log.actor)
                else
                  InfoItem.person('Akter', log.actor, photoKey: log.actorPhotoKey, starred: log.isActorSystemAdmin),
                InfoItem('Vrijeme', DateFormatter.dateTimeComma(log.createdAt)),
                InfoItem('Zapis', AuditLabels.entityType(log.entityType)),
                if (log.description case final description?) InfoItem('Opis', description, wide: true),
              ],
            ),
            PanelContentSection(
              title: 'Promjene',
              child: log.entityType == AuditLabels.card
                  ? _CardChanges(log: log)
                  : _Changes(changes: AuditLabels.changes(log)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nazivi statusa kartice su u šifarniku, pa se promjene prikažu tek kad se on pročita.
class _CardChanges extends ConsumerWidget {
  const _CardChanges({required this.log});

  final AuditLogResponse log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(cardStatusesProvider)) {
      AsyncData(:final value) => _Changes(
        changes: AuditLabels.changes(log, cardStatuses: {for (final status in value) status.code: status.name}),
      ),
      AsyncError(:final error) => ErrorState(
        title: 'Promjene nisu učitane',
        message: ApiException.messageOf(error),
        onRetry: () => ref.invalidate(cardStatusesProvider),
      ),
      _ => const SkeletonRow(),
    };
  }
}

/// Tabela Polje / Staro / Novo.
class _Changes extends StatelessWidget {
  const _Changes({required this.changes});

  final List<AuditChange> changes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme.bodySmall;
    final secondary = text?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    // Isto kao zaglavlje tabele (2d)
    final header = theme.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: context.torvinColors.neutralChip,
    );
    if (changes.isEmpty) {
      return Text('Vrijednosti nisu zabilježene.', style: secondary);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(theme, [Text('Polje', style: header), Text('Staro', style: header), Text('Novo', style: header)]),
        for (final change in changes)
          _row(theme, [
            Text(change.field, style: secondary),
            Text(change.oldValue, style: text),
            Text(change.newValue, style: text?.copyWith(fontWeight: FontWeight.w600)),
          ]),
      ],
    );
  }

  static Widget _row(ThemeData theme, List<Widget> cells) => Container(
    padding: const EdgeInsets.symmetric(vertical: AppConstants.spacingSM),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, cell) in cells.indexed) ...[
          if (index > 0) const SizedBox(width: AppConstants.spacingSM),
          Expanded(child: cell),
        ],
      ],
    ),
  );
}
