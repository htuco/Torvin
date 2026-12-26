import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../shared/admin_cancel_dialog.dart';
import '../../../shared/details_panel.dart';
import '../../../shared/system_admin.dart';
import '../../../shared/user_avatar.dart';
import '../data/administrator_response.dart';

class AdministratorStatusChip extends StatelessWidget {
  const AdministratorStatusChip(this.administrator, {super.key});

  final AdministratorResponse administrator;

  @override
  Widget build(BuildContext context) =>
      StatusChip(label: administrator.status.label, tone: administrator.status.tone, compact: true);
}

/// Detalji odabranog administratora: podaci, nova lozinka i deaktivacija ili aktivacija. Račun administratora sistema se
/// ovdje samo gleda.
class AdministratorDetailsPanel extends StatelessWidget {
  const AdministratorDetailsPanel({
    super.key,
    required this.administrator,
    required this.onClose,
    required this.onResetPassword,
    required this.onDeactivate,
    required this.onActivate,
  });

  static const String protectedReason = 'Račun administratora sistema se ne mijenja ovdje.';

  final AdministratorResponse administrator;
  final VoidCallback onClose;
  final VoidCallback onResetPassword;
  final VoidCallback onDeactivate;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final lastLogin = administrator.lastLoginAt;
    final disabled = administrator.isSystemAdmin ? protectedReason : null;

    return PanelCard(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelHeader(
              avatar: UserAvatar(
                firstName: administrator.firstName,
                lastName: administrator.lastName,
                photoKey: administrator.photoKey,
                large: true,
              ),
              title: administrator.fullName,
              starred: administrator.isSystemAdmin,
              status: AdministratorStatusChip(administrator),
              onClose: onClose,
            ),
            PanelSection(
              title: 'Račun',
              items: [
                InfoItem('Korisničko ime', administrator.username),
                InfoItem('Uloga', administrator.isSystemAdmin ? SystemAdminStar.label : 'Administrator'),
                InfoItem('E-mail', administrator.email, wide: true),
                InfoItem('Dodan', DateFormatter.date(administrator.createdAt)),
                InfoItem('Posljednja prijava', lastLogin == null ? 'Nikad' : DateFormatter.dateTimeComma(lastLogin)),
              ],
            ),
            PanelLinks(
              children: [
                DisabledReason(
                  reason: disabled,
                  child: OutlinedButton.icon(
                    style: PanelLinks.pairStyle,
                    onPressed: disabled == null ? onResetPassword : null,
                    icon: const Icon(LucideIcons.keyRound, size: AppConstants.detailsActionIconSize),
                    label: const Text('Nova lozinka'),
                  ),
                ),
                if (administrator.isActive)
                  AdminCancelButton(label: 'Deaktiviraj', onPressed: onDeactivate, disabledReason: disabled)
                else
                  OutlinedButton.icon(
                    style: PanelLinks.pairStyle,
                    onPressed: onActivate,
                    icon: const Icon(LucideIcons.userCheck, size: AppConstants.detailsActionIconSize),
                    label: const Text('Aktiviraj'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
