import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/design_system/mova_theme.dart';
import 'package:mova_app/design_system/widgets.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: MovaTheme.dark(),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('primary button shows a spinner and ignores taps while loading',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      _host(
        MovaPrimaryButton(
          label: 'Entrar',
          loading: true,
          onPressed: () => taps++,
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(taps, 0);
  });

  testWidgets('primary button calls onPressed when idle', (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      _host(MovaPrimaryButton(label: 'Entrar', onPressed: () => taps++)),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(taps, 1);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('error banner renders the message', (tester) async {
    await tester.pumpWidget(
      _host(const MovaErrorBanner(message: 'Sem ligação ao servidor.')),
    );

    expect(find.text('Sem ligação ao servidor.'), findsOneWidget);
  });

  testWidgets('card forwards taps when onTap is provided', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      _host(
        MovaCard(
          onTap: () => tapped = true,
          child: const Text('Abrir perfil'),
        ),
      ),
    );

    await tester.tap(find.text('Abrir perfil'));
    await tester.pump();

    expect(tapped, isTrue);
  });
}
