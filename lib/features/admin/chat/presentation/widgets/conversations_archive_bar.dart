import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/app_localizations.dart';

/// Barra sobre la lista de conversaciones que indica qué se está viendo
/// (solo las recientes o todas) y permite cambiar entre ambas.
class ConversationsArchiveBar extends StatelessWidget {
  const ConversationsArchiveBar({
    super.key,
    required this.showArchived,
    required this.recentDays,
    required this.onToggle,
    this.isBusy = false,
  });

  /// true = se están viendo todas, incluidas las archivadas.
  final bool showArchived;

  /// Días que abarca la vista de recientes.
  final int recentDays;

  final VoidCallback onToggle;

  /// Mientras se recarga, el botón se desactiva para no encadenar peticiones.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacing16,
        0,
        AppTheme.spacing8,
        0,
      ),
      child: Row(
        children: [
          Icon(
            showArchived ? Icons.all_inbox_outlined : Icons.schedule,
            size: 16,
            color: AppColors.getTextSecondaryColor(context),
          ),
          const SizedBox(width: AppTheme.spacing8),
          Expanded(
            child: Text(
              showArchived
                  ? s.admin_chat_archive_showing_all
                  : s.admin_chat_archive_showing_recent(recentDays),
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.getTextSecondaryColor(context),
                  ),
            ),
          ),
          TextButton(
            onPressed: isBusy ? null : onToggle,
            style: TextButton.styleFrom(foregroundColor: AppColors.gold),
            child: Text(
              showArchived
                  ? s.admin_chat_archive_hide
                  : s.admin_chat_archive_show,
            ),
          ),
        ],
      ),
    );
  }
}
