import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsecare/ui/core/theme/app_theme.dart';
import 'package:pulsecare/ui/features/home/widgets/cyclic_sigh_card.dart';
import 'package:pulsecare/ui/features/home/widgets/grounding_card.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('GroundingCard completes 5-4-3-2-1 flow with skip and feeling feedback', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrap(const GroundingCard(highlighted: true)));
    await tester.pumpAndSettle();

    expect(find.text('Encontre 5 coisas que você vê'), findsOneWidget);
    final nextBtn = find.widgetWithText(FilledButton, 'Próximo');
    expect(tester.widget<FilledButton>(nextBtn).onPressed, isNull);

    // Tap all 5 circles
    for (var i = 1; i <= 5; i++) {
      await tester.tap(find.bySemanticsLabel('Marcar item $i'));
      await tester.pump();
    }
    expect(tester.widget<FilledButton>(nextBtn).onPressed, isNotNull);
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // Step 2: 4 things you can touch
    expect(find.text('Encontre 4 coisas que você pode tocar'), findsOneWidget);
    for (var i = 1; i <= 4; i++) {
      await tester.tap(find.bySemanticsLabel('Marcar item $i'));
      await tester.pump();
    }
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // Step 3: 3 sounds
    expect(find.text('Encontre 3 sons que você ouve'), findsOneWidget);
    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.bySemanticsLabel('Marcar item $i'));
      await tester.pump();
    }
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // Step 4: 2 smells -> skip
    expect(find.text('Encontre 2 cheiros que você sente'), findsOneWidget);
    await tester.tap(find.text('Pular esta etapa'));
    await tester.pumpAndSettle();

    // Step 5: 1 taste -> mark and Concluir
    expect(find.text('Encontre 1 sabor ou sensação na boca'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Marcar item 1'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Concluir'));
    await tester.pumpAndSettle();

    expect(find.text('Muito bem! Como você se sente agora?'), findsOneWidget);
    await tester.tap(find.text('Ainda agitado'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Experimente agora o Suspiro Cíclico logo acima para acalmar o corpo.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('CyclicSighCard advances through phases and switches duration', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_wrap(const CyclicSighCard(highlighted: true)));
    await tester.pumpAndSettle();

    expect(find.text('Pronto'), findsOneWidget);
    expect(find.text('Ciclo 0/12 • 2:00 restantes'), findsOneWidget);

    await tester.tap(find.text('Iniciar Suspiro'));
    await tester.pump();
    expect(find.text('Inspire pelo nariz'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Mais um pouco'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Solte devagar pela boca'), findsOneWidget);

    await tester.tap(find.text('Pausar Suspiro'));
    await tester.pump();

    await tester.tap(find.text('5 min'));
    await tester.pump();
    expect(find.textContaining('/30'), findsOneWidget);
  });
}
