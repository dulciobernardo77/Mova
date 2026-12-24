import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/offline_providers.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';
import 'package:mova_app/core/offline/rejections.dart';
import 'package:mova_app/core/offline/sync_controller.dart';
import 'package:mova_app/design_system/mova_theme.dart';
import 'package:mova_app/features/shell/presentation/sync_banner.dart';

const ApiException _invalidMeal = ApiException(
  code: 'invalid_kcal_range',
  message: 'kcal out of range',
  statusCode: 400,
);

RejectedWrite _rejectedMeal() {
  return RejectedWrite.fromWrite(
    PendingWrite(
      clientId: 'a',
      method: 'POST',
      path: '/api/v1/nutrition/meals',
      body: <String, dynamic>{
        'clientId': 'a',
        'mealType': 'LUNCH',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'label': 'Muamba', 'grams': 350, 'kcal': 623},
        ],
      },
      createdAt: DateTime(2026, 12, 15, 8),
    ),
    _invalidMeal,
    at: DateTime(2026, 12, 15, 9),
  );
}

Future<SyncController> _pumpBanner(
  WidgetTester tester, {
  required Outbox outbox,
  required RejectionStore rejections,
  required List<PendingWrite> sent,
}) async {
  final sync = SyncController(
    OutboxRunner(outbox: outbox, send: (write) async => sent.add(write)),
    outbox,
    rejectionStore: rejections,
    retryInterval: const Duration(days: 1),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        syncProvider.overrideWith((ref) => sync),
      ],
      child: MaterialApp(
        theme: MovaTheme.dark(),
        home: const Scaffold(body: SyncBanner()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return sync;
}

void main() {
  testWidgets('a persisted rejection stays visible and can be corrected and retried',
      (tester) async {
    final store = MemoryStore();
    final outbox = Outbox(store, userId: 'user-1');
    final rejections = RejectionStore(store, userId: 'user-1');
    await rejections.save(_rejectedMeal());
    final sent = <PendingWrite>[];

    await _pumpBanner(
      tester,
      outbox: outbox,
      rejections: rejections,
      sent: sent,
    );

    // Restored from disk on startup, so the user sees it after a restart.
    expect(
      find.text('1 operação rejeitada pelo servidor · kcal out of range'),
      findsOneWidget,
    );

    await tester.tap(find.text('Rever'));
    await tester.pumpAndSettle();

    expect(find.text('Operações rejeitadas'), findsOneWidget);
    expect(find.text('Refeição'), findsOneWidget);
    expect(find.text('kcal out of range'), findsOneWidget);
    expect(find.text('Repetir'), findsOneWidget);
    expect(find.text('Corrigir'), findsOneWidget);
    expect(find.text('Descartar'), findsOneWidget);

    await tester.tap(find.text('Corrigir'));
    await tester.pumpAndSettle();

    expect(find.text('Corrigir operação'), findsOneWidget);
    expect(find.textContaining('"mealType": "LUNCH"'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Repetir'));
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    expect(sent.single.clientId, 'a');
    expect(sent.single.body['clientId'], 'a');
    expect(await rejections.all(), isEmpty);
    expect(find.text('Nada por resolver.'), findsOneWidget);
  });

  testWidgets('a restored rejection can be discarded', (tester) async {
    final store = MemoryStore();
    final outbox = Outbox(store, userId: 'user-1');
    final rejections = RejectionStore(store, userId: 'user-1');
    await rejections.save(_rejectedMeal());

    await _pumpBanner(
      tester,
      outbox: outbox,
      rejections: rejections,
      sent: <PendingWrite>[],
    );

    await tester.tap(find.text('Rever'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(await rejections.all(), isEmpty);
    expect(find.text('Nada por resolver.'), findsOneWidget);
  });
}
