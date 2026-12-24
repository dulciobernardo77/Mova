import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';

/// Free session tracker.
///
/// GPS capture, map rendering and server-side storage land with the activity
/// module; until then the app keeps a local, offline-friendly stopwatch so the
/// training loop already works on a phone with no data.
class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _Modality {
  const _Modality(this.label, this.icon, this.kcalPerMinute);

  final String label;
  final IconData icon;
  final double kcalPerMinute;
}

class _FinishedSession {
  const _FinishedSession({
    required this.modality,
    required this.elapsed,
    required this.kcal,
  });

  final String modality;
  final Duration elapsed;
  final int kcal;
}

class _ActivityPageState extends State<ActivityPage> {
  static const List<_Modality> _modalities = <_Modality>[
    _Modality('Caminhada', Icons.directions_walk, 4.5),
    _Modality('Corrida', Icons.directions_run, 10),
    _Modality('Bicicleta', Icons.pedal_bike, 7.5),
  ];

  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  int _selected = 0;
  _FinishedSession? _last;

  _Modality get _modality => _modalities[_selected];

  int get _kcal => (_watch.elapsed.inSeconds / 60 * _modality.kcalPerMinute).round();

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _watch.start();
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    setState(() {});
  }

  void _pause() {
    _watch.stop();
    _ticker?.cancel();
    setState(() {});
  }

  void _finish() {
    _watch.stop();
    _ticker?.cancel();

    final finished = _FinishedSession(
      modality: _modality.label,
      elapsed: _watch.elapsed,
      kcal: _kcal,
    );

    setState(() {
      _last = finished;
      _watch.reset();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sessão guardada: ${_formatDuration(finished.elapsed)} · ${finished.kcal} kcal',
        ),
      ),
    );
  }

  void _discard() {
    _watch.stop();
    _watch.reset();
    _ticker?.cancel();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final running = _watch.isRunning;
    final started = _watch.elapsed > Duration.zero;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () {
            // Deep links open this route without a stack to pop.
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/app/home');
            }
          },
        ),
        title: const Text('Atividade'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: <Widget>[
          MovaCard(
            highlighted: true,
            padding: const EdgeInsets.all(22),
            child: Column(
              children: <Widget>[
                Text(
                  _modality.label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: MovaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _formatDuration(_watch.elapsed),
                  style: const TextStyle(
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -2,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_kcal.toStringAsFixed(0)} kcal estimadas',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: MovaColors.lime,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: MovaPrimaryButton(
                        label: running
                            ? 'Pausar'
                            : (started ? 'Retomar' : 'Iniciar sessão'),
                        onPressed: running ? _pause : _start,
                      ),
                    ),
                    if (started) ...<Widget>[
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
                        child: OutlinedButton(
                          onPressed: _finish,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: MovaColors.textPrimary,
                            side: const BorderSide(color: MovaColors.stroke, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Terminar'),
                        ),
                      ),
                    ],
                  ],
                ),
                if (started) ...<Widget>[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _discard,
                    style: TextButton.styleFrom(
                      foregroundColor: MovaColors.textSecondary,
                    ),
                    child: const Text('Descartar'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const MovaSectionHeader(title: 'Modalidade'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (var index = 0; index < _modalities.length; index++)
                MovaPill(
                  label: _modalities[index].label,
                  selected: index == _selected,
                  onTap: running
                      ? null
                      : () => setState(() => _selected = index),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (_last != null) ...<Widget>[
            const MovaSectionHeader(title: 'Última sessão'),
            MovaCard(
              child: Row(
                children: <Widget>[
                  Container(
                    height: 46,
                    width: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MovaColors.lime.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.check,
                      size: 20,
                      color: MovaColors.lime,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _last!.modality,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_formatDuration(_last!.elapsed)} · ${_last!.kcal} kcal',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: MovaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
          ],
          MovaCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.satellite_alt, size: 20, color: MovaColors.lime),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'GPS na próxima fase',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'A captura de percurso, o mapa e a sincronização automática com o '
                        'servidor chegam com o módulo de atividades. Até lá, as sessões ficam '
                        'neste dispositivo e funcionam sem internet.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: MovaColors.textSecondary.withValues(alpha: 0.95),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }
}
