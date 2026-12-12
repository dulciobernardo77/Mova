import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Spacer(),
              const _BrandMark(),
              const SizedBox(height: 26),
              Text(
                'Treina. Come.\nEvolui.',
                style: textTheme.displaySmall?.copyWith(height: 1.02),
              ),
              const SizedBox(height: 16),
              const Text(
                'O ecossistema fitness feito para África. Treinos em casa ou no ginásio, '
                'nutrição com comida local e uma comunidade que te puxa para cima.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: MovaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 26),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  MovaPill(label: 'Funge no plano'),
                  MovaPill(label: 'Treino sem equipamento'),
                  MovaPill(label: 'Funciona offline'),
                ],
              ),
              const Spacer(),
              MovaPrimaryButton(
                label: 'Criar conta',
                onPressed: () => context.push('/register'),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => context.push('/login'),
                  child: const Text('Já tenho conta'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          height: 46,
          width: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: MovaColors.lime,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            'M',
            style: TextStyle(
              color: MovaColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Text(
          'MOVA',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 3.2,
          ),
        ),
      ],
    );
  }
}
