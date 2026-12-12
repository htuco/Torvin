import 'package:flutter/material.dart' show DateTimeRange;
import 'package:torvin_core/torvin_core.dart';

import 'reversal_detail_response.dart';

/// Zahtjevi za poništenje svih korisnika za administratora (`admin/reversal-requests`). Odluku provjerava server
/// (`ReversalRequestStateMachine`), a odobravanje knjiži korektivnu transakciju u jednoj DB transakciji.
class AdminReversalsRepository {
  const AdminReversalsRepository(this._api);

  /// Fiksna veličina stranice tabele admina (odluka 2026-12-10, bez izbora "Redova po stranici").
  static const int pageSize = 10;

  final ApiClient _api;

  /// Najnoviji prvi (sort na serveru). Period je po lokalnim danima, a kraj je isključiv na serveru, pa se šalje
  /// početak dana poslije zadnjeg, kao na historiji transakcija.
  Future<PagedResult<ReversalRequestResponse>> getPage({
    required int page,
    ReversalRequestStatus? status,
    DateTimeRange? period,
    String fts = '',
  }) async {
    final json = await _api.get(
      '/admin/reversal-requests',
      query: {
        'page': page,
        'pageSize': pageSize,
        'status': status?.apiName,
        'dateFrom': period == null ? null : DateFormatter.dayStartUtc(period.start),
        'dateTo': period == null
            ? null
            : DateFormatter.dayStartUtc(DateTime(period.end.year, period.end.month, period.end.day + 1)),
        'fts': fts.isEmpty ? null : fts,
      },
    );
    return PagedResult.fromJson(json!, ReversalRequestResponse.fromJson);
  }

  /// Broj zahtjeva na čekanju za badge u meniju: ukupan broj iz stranice s jednim redom, bez posebnog endpointa.
  Future<int> pendingCount() async {
    final json = await _api.get(
      '/admin/reversal-requests',
      query: {'page': 1, 'pageSize': 1, 'status': ReversalRequestStatus.pending.apiName},
    );
    return json!['totalCount'] as int;
  }

  Future<ReversalRequestDetailResponse> getById(int id) async =>
      ReversalRequestDetailResponse.fromJson((await _api.get('/admin/reversal-requests/$id'))!);

  /// Vraća osvježen detalj: status Odobren i broj korektivne transakcije.
  Future<ReversalRequestDetailResponse> approve(int id) async =>
      ReversalRequestDetailResponse.fromJson((await _api.post('/admin/reversal-requests/$id/approve'))!);

  Future<ReversalRequestDetailResponse> reject(int id, {required String reason}) async =>
      ReversalRequestDetailResponse.fromJson(
        (await _api.post('/admin/reversal-requests/$id/reject', body: {'reason': reason}))!,
      );
}
