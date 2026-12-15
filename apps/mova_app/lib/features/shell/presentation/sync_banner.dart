import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/offline_providers.dart';
import '../../../design_system/mova_theme.dart';

/// Slim status strip above the tabs: it only appears when something is queued or the
/// phone lost the network, so it never steals space from a working app.
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProvider);
    if (!sync.needsAttention) {
      return const SizedBox.shrink();
    }

    final queued = sync.pending == 1
        ? '1 registo por enviar'
        : '${sync.pending} registos por enviar';
    final rejected = sync.rejected == 1
        ? '1 operação rejeitada pelo servidor'
        : '${sync.rejected} operações rejeitadas pelo servidor';
    final reason = sync.lastRejection?.trim();

    final String message;
    if (sync.hasRejected) {
      message = (reason == null || reason.isEmpty)
          ? rejected
          : '$rejected · $reason';
    } else if (!sync.online) {
      message = sync.hasPending
          ? 'Sem ligação · $queued'
          : 'Sem ligação · a mostrar dados guardados';
    } else {
      message = sync.lastError ?? queued;
    }

    return Material(
      color: MovaColors.surfaceHigh,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: <Widget>[
              Icon(
                sync.hasRejected
                    ? Icons.error_outline
                    : (sync.online
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_off),
                size: 17,
                color: sync.hasRejected
                    ? MovaColors.danger
                    : (sync.online ? MovaColors.lime : MovaColors.textSecondary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MovaColors.textPrimary,
                  ),
                ),
              ),
              if (sync.flushing)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: MovaColors.lime,
                    ),
                  ),
                )
              else if (sync.hasPending)
                TextButton(
                  onPressed: () => ref.read(syncProvider.notifier).flush(),
                  child: const Text('Sincronizar'),
                )
              else if (sync.hasRejected)
                TextButton(
                  onPressed: () =>
                      ref.read(syncProvider.notifier).dismissRejection(),
                  child: const Text('Fechar'),
                )
              else
                const TextButton(
                  onPressed: null,
                  child: Text('Sincronizar'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
