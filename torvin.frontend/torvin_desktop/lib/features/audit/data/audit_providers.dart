import 'package:material_ui/material_ui.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:torvin_core/torvin_core.dart';

import 'admin_audit_repository.dart';
import 'audit_log_response.dart';

/// Filteri audit traga i stranica. Podrazumijevano su svi zapisi.
class AuditFilter {
  const AuditFilter({this.action, this.entityType, this.period, this.fts = '', this.page = 1});

  /// `null` je "Sve akcije".
  final String? action;

  /// `null` je "Svi zapisi".
  final String? entityType;
  final DateTimeRange? period;
  final String fts;
  final int page;

  bool get isDefault => action == null && entityType == null && period == null && fts.isEmpty;
}

/// Promjena filtera vraća tabelu na prvu stranicu, jer stara stranica u novom filteru možda ne postoji.
class AuditFilterNotifier extends Notifier<AuditFilter> {
  @override
  AuditFilter build() => const AuditFilter();

  void setAction(String? action) =>
      state = AuditFilter(action: action, entityType: state.entityType, period: state.period, fts: state.fts);

  void setEntityType(String? entityType) =>
      state = AuditFilter(action: state.action, entityType: entityType, period: state.period, fts: state.fts);

  void setPeriod(DateTimeRange? period) =>
      state = AuditFilter(action: state.action, entityType: state.entityType, period: period, fts: state.fts);

  void setSearch(String fts) =>
      state = AuditFilter(action: state.action, entityType: state.entityType, period: state.period, fts: fts);

  void goToPage(int page) => state = AuditFilter(
    action: state.action,
    entityType: state.entityType,
    period: state.period,
    fts: state.fts,
    page: page,
  );

  void clear() => state = const AuditFilter();
}

final auditFilterProvider = NotifierProvider.autoDispose<AuditFilterNotifier, AuditFilter>(AuditFilterNotifier.new);

/// Jedna stranica tabele za trenutni filter.
final auditListProvider = FutureProvider.autoDispose<PagedResult<AuditLogResponse>>((ref) {
  final filter = ref.watch(auditFilterProvider);
  return ref
      .read(adminAuditRepositoryProvider)
      .getPage(
        page: filter.page,
        action: filter.action,
        entityType: filter.entityType,
        period: filter.period,
        fts: filter.fts,
      );
}, retry: noRetry);

/// Broj svih zapisa u zaglavlju, nezavisno od filtera.
final auditCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.read(adminAuditRepositoryProvider).count(),
  retry: noRetry,
);

/// Zapis čiji su detalji otvoreni desno. Čuva se cijeli red, jer već nosi sve što panel prikazuje.
class SelectedAuditLog extends Notifier<AuditLogResponse?> {
  @override
  AuditLogResponse? build() => null;

  void select(AuditLogResponse? log) => state = log;
}

final selectedAuditLogProvider = NotifierProvider.autoDispose<SelectedAuditLog, AuditLogResponse?>(
  SelectedAuditLog.new,
);
