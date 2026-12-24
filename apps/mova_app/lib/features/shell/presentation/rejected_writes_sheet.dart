import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/rejections.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';

/// Opens the list of writes the server refused, with the actions to fix,
/// resend or discard each one.
Future<void> showRejectedWritesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: MovaColors.surfaceHigh,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const RejectedWritesSheet(),
  );
}

class RejectedWritesSheet extends ConsumerWidget {
  const RejectedWritesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rejections = ref.watch(syncProvider.select((sync) => sync.rejections));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Operações rejeitadas',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              const Text(
                'O servidor recusou estas operações. Corrige o que for preciso ou repete: '
                'o reenvio usa o mesmo identificador, por isso não cria duplicados.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: MovaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              if (rejections.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'Nada por resolver.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: rejections.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _RejectionTile(rejection: rejections[index]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectionTile extends ConsumerWidget {
  const _RejectionTile({required this.rejection});

  final RejectedWrite rejection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.read(syncProvider.notifier);

    return MovaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.error_outline,
                size: 18,
                color: MovaColors.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _operationLabel(rejection),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _formatDate(rejection.rejectedAt),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: MovaColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rejection.message,
            style: const TextStyle(fontSize: 13.5, color: MovaColors.danger),
          ),
          const SizedBox(height: 4),
          Text(
            '${rejection.code} · ${rejection.method} ${rejection.path}',
            style: const TextStyle(
              fontSize: 11.5,
              color: MovaColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 2,
            children: <Widget>[
              TextButton(
                onPressed: () => sync.retryRejection(rejection.clientId),
                child: const Text('Repetir'),
              ),
              TextButton(
                onPressed: () => _correct(context, ref),
                child: const Text('Corrigir'),
              ),
              TextButton(
                onPressed: () => sync.discardRejection(rejection.clientId),
                style: TextButton.styleFrom(
                  foregroundColor: MovaColors.textSecondary,
                ),
                child: const Text('Descartar'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _correct(BuildContext context, WidgetRef ref) async {
    final corrected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _CorrectionDialog(rejection: rejection),
    );
    if (corrected != null) {
      await ref
          .read(syncProvider.notifier)
          .retryRejection(rejection.clientId, body: corrected);
    }
  }
}

class _CorrectionDialog extends StatefulWidget {
  const _CorrectionDialog({required this.rejection});

  final RejectedWrite rejection;

  @override
  State<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends State<_CorrectionDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(widget.rejection.body),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final decoded = jsonDecode(_controller.text.trim());
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('not an object');
      }
      Navigator.of(context).pop(decoded);
    } on FormatException {
      setState(() => _error = 'O conteúdo tem de ser um objecto JSON válido.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: MovaColors.surfaceHigh,
      title: const Text('Corrigir operação'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.rejection.message,
              style: const TextStyle(fontSize: 13, color: MovaColors.danger),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              minLines: 6,
              maxLines: 10,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.4,
              ),
              decoration: const InputDecoration(
                labelText: 'Dados da operação (JSON)',
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: MovaColors.danger),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'O identificador da operação é sempre preservado para evitar duplicados.',
              style: TextStyle(
                fontSize: 11.5,
                color: MovaColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Guardar e repetir'),
        ),
      ],
    );
  }
}

String _operationLabel(RejectedWrite rejection) {
  final path = rejection.path;
  if (path.startsWith('/api/v1/nutrition/meals')) {
    return 'Refeição';
  }
  if (path.startsWith('/api/v1/nutrition/water')) {
    return 'Água';
  }
  if (path.startsWith('/api/v1/training/sessions')) {
    return 'Sessão de treino';
  }
  if (path.startsWith('/api/v1/training/plans')) {
    return 'Plano de treino';
  }
  if (path.startsWith('/api/v1/me')) {
    return 'Perfil';
  }
  return '${rejection.method} $path';
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} $hour:$minute';
}
