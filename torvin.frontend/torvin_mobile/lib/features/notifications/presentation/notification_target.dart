import '../../../app/router/app_routes.dart';
import '../data/notification_response.dart';

/// Ekran na koji vodi dodir na notifikaciju, po vrsti i `relatedEntityId` (isto kao `NotificationTemplates` na
/// backendu). `null` znači da notifikacija nema svoj ekran, pa se samo označi pročitanom: poništena transakcija
/// pokazuje na zahtjev za poništenje, koji mobilna nema kao ekran, a ostale vrste još nemaju ekrane.
String? notificationRoute(NotificationResponse notification) {
  final id = notification.relatedEntityId;
  if (id == null) {
    return null;
  }

  return switch (notification.type) {
    // Anomalija kaže "ako niste vi, blokirajte karticu", pa vodi na transakciju o kojoj se radi
    NotificationType.transactionReceived ||
    NotificationType.transactionSent ||
    NotificationType.anomaly => AppRoutes.transactionDetails(id),
    NotificationType.moneyRequest => AppRoutes.moneyRequestDetails(id),
    NotificationType.standingOrderExecuted => AppRoutes.standingOrderDetails(id),
    NotificationType.savingsGoalReached => AppRoutes.savingsGoalDetails(id),
    NotificationType.cardBlocked || NotificationType.cardStatusChanged => AppRoutes.cardDetails(id),
    // Sistemska notifikacija je objava administracije, a `relatedEntityId` je obavijest
    NotificationType.system => AppRoutes.newsDetails(id),
    _ => null,
  };
}
