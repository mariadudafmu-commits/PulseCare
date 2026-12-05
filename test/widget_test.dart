import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsecare/data/repositories/wellness_repository.dart';
import 'package:pulsecare/domain/models/ai_insight.dart';
import 'package:pulsecare/domain/models/check_in.dart';
import 'package:pulsecare/domain/services/behavioral_analyzer.dart';
import 'package:pulsecare/main.dart';

class _FakeWellnessRepository implements WellnessRepository {
  List<CheckIn> _items = <CheckIn>[
    CheckIn(
      id: 'init-1',
      mood: 4,
      sleepHours: 7.5,
      sleepQuality: SleepQuality.good,
      stressLevel: 4,
      tags: const ['Faculdade / TCC'],
      note: 'Dia equilibrado.',
      createdAt: DateTime(2026, 12, 2, 18),
    ),
    CheckIn(
      id: 'init-2',
      mood: 4,
      sleepHours: 7.0,
      sleepQuality: SleepQuality.good,
      stressLevel: 3,
      tags: const ['Pausa / Lazer'],
      createdAt: DateTime(2026, 12, 1, 18),
    ),
  ];

  AiInsight? _insight;

  @override
  bool get isCloudConnected => false;

  @override
  bool get isGeminiEnabled => false;

  @override
  Future<List<CheckIn>> getCheckIns() async => List<CheckIn>.from(_items);

  @override
  Future<AiInsight?> getLatestInsight() async => _insight;

  @override
  Future<CheckInSubmissionResult> submitCheckIn({
    required int mood,
    required double sleepHours,
    required SleepQuality sleepQuality,
    required int stressLevel,
    String? note,
    List<String> tags = const <String>[],
  }) async {
    final created = CheckIn(
      id: 'fake-${_items.length + 1}',
      mood: mood,
      sleepHours: sleepHours,
      sleepQuality: sleepQuality,
      stressLevel: stressLevel,
      note: note,
      tags: tags.isEmpty ? const ['Rotina Geral'] : tags,
      createdAt: DateTime(2026, 12, 3, 19),
    );
    _items = [created, ..._items];
    _insight = BehavioralAnalyzer.buildOfflineInsight(_items);
    return CheckInSubmissionResult(checkIn: created, insight: _insight!);
  }

  @override
  Future<void> deleteCheckIn(String checkInId) async {
    _items = _items.where((e) => e.id != checkInId).toList();
  }

  @override
  Future<AiInsight> refreshAiInsight(List<CheckIn> checkIns) async {
    _insight = BehavioralAnalyzer.buildOfflineInsight(checkIns);
    return _insight!;
  }

  @override
  Future<List<CheckIn>> simulateBurnout() async {
    _items = [
      CheckIn(
        id: 'b1',
        mood: 1,
        sleepHours: 4.5,
        sleepQuality: SleepQuality.poor,
        stressLevel: 9,
        tags: const ['Trabalho', 'Provas / Prazos'],
        createdAt: DateTime(2026, 12, 3, 19),
      ),
      CheckIn(
        id: 'b2',
        mood: 2,
        sleepHours: 5.0,
        sleepQuality: SleepQuality.poor,
        stressLevel: 9,
        tags: const ['Trabalho'],
        createdAt: DateTime(2026, 12, 2, 19),
      ),
    ];
    _insight = BehavioralAnalyzer.buildOfflineInsight(_items);
    return List<CheckIn>.from(_items);
  }

  @override
  Future<List<CheckIn>> restoreDemoBaseline() async {
    _items = [
      CheckIn(
        id: 'r1',
        mood: 4,
        sleepHours: 7.5,
        sleepQuality: SleepQuality.good,
        stressLevel: 3,
        tags: const ['Exercício'],
        createdAt: DateTime(2026, 12, 3, 19),
      ),
    ];
    _insight = BehavioralAnalyzer.buildOfflineInsight(_items);
    return List<CheckIn>.from(_items);
  }
}

void main() {
  testWidgets(
    'Full QA flow across Check-in, Análise IA, Autocuidado, Histórico, and Burnout simulation',
    (WidgetTester tester) async {
      // Compact Android phone viewport to also catch any horizontal overflows.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeRepo = _FakeWellnessRepository();
      await tester.pumpWidget(PulseCareApp(repositoryOverride: fakeRepo));
      await tester.pumpAndSettle();

      // 1. Check-in tab
      expect(find.text('1. Como você está agora?'), findsOneWidget);
      expect(find.text('Equilibrado'), findsOneWidget);

      await tester.tap(find.text('Bem'));
      await tester.pump();

      final noteFinder = find.byType(TextField);
      await tester.ensureVisible(noteFinder);
      await tester.enterText(noteFinder, 'Foco no TCC hoje.');

      final submitBtn = find.text('Registrar Check-in Diário');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Check-in salvo com sucesso!'), findsOneWidget);

      // 2. Simulate Burnout button switches header pill to Alerta de Exaustão
      await tester.tap(find.text('Simular Exaustão'));
      await tester.pumpAndSettle();
      expect(find.text('Alerta de Exaustão'), findsOneWidget);

      // 3. Análise IA tab
      await tester.tap(find.text('Análise IA'));
      await tester.pumpAndSettle();
      expect(find.text('Índice Preventivo de Sobrecarga'), findsOneWidget);
      expect(find.text('Evolução: Estresse vs. Sono'), findsOneWidget);
      expect(find.text('Padrões Comportamentais'), findsOneWidget);

      // 4. Autocuidado tab: Breathing + 2-min Active Break + CVV Support
      await tester.tap(find.text('Autocuidado'));
      await tester.pumpAndSettle();
      expect(find.text('Respiração Guiada'), findsOneWidget);
      expect(find.text('Prioritário Hoje'), findsOneWidget);

      await tester.tap(find.text('Calma 4-7-8'));
      await tester.pump();
      final startBreath = find.text('Iniciar Respiração');
      await tester.ensureVisible(startBreath);
      await tester.tap(startBreath);
      await tester.pump();
      expect(find.text('Pausar Respiração'), findsOneWidget);
      await tester.tap(find.text('Pausar Respiração'));
      await tester.pump();

      final startStretch = find.text('Iniciar Pausa');
      await tester.ensureVisible(startStretch);
      await tester.tap(startStretch);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('01:58'), findsOneWidget);
      await tester.tap(find.text('Zerar'));
      await tester.pump();
      expect(find.text('02:00'), findsOneWidget);

      // 5. Histórico tab
      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      expect(find.text('Histórico de Check-ins'), findsOneWidget);
      expect(find.text('2 registros'), findsOneWidget);
    },
  );
}
