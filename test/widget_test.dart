import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulsecare/data/repositories/wellness_repository.dart';
import 'package:pulsecare/data/services/supabase_wellness_service.dart';
import 'package:pulsecare/domain/models/ai_insight.dart';
import 'package:pulsecare/domain/models/check_in.dart';
import 'package:pulsecare/domain/services/behavioral_analyzer.dart';
import 'package:pulsecare/main.dart';
import 'package:pulsecare/ui/core/theme/app_theme.dart';
import 'package:pulsecare/ui/features/auth/view_models/auth_view_model.dart';
import 'package:pulsecare/ui/features/auth/views/auth_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    int anxietyLevel = 4,
    bool sleepLogged = true,
    String? note,
    List<String> tags = const <String>[],
  }) async {
    final created = CheckIn(
      id: 'fake-${_items.length + 1}',
      mood: mood,
      sleepHours: sleepHours,
      sleepQuality: sleepQuality,
      stressLevel: stressLevel,
      anxietyLevel: anxietyLevel,
      sleepLogged: sleepLogged,
      note: note,
      tags: tags.isEmpty ? const ['Rotina Geral'] : tags,
      createdAt: DateTime.now(),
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

      // 1. Check-in tab (first check-in of the day shows Sleep + Anxiety + Stress)
      expect(find.text('1. Como você está agora?'), findsOneWidget);
      expect(find.text('2. Sono na última noite'), findsOneWidget);
      expect(find.text('3. Nível de ansiedade'), findsOneWidget);
      expect(find.text('4. Nível de estresse e rotina'), findsOneWidget);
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

      expect(find.text('Check-in registrado!'), findsOneWidget);

      // Sleep card is now hidden for subsequent check-ins on the same day,
      // and remaining cards renumber dynamically (1., 2., 3.).
      expect(find.text('2. Sono na última noite'), findsNothing);
      expect(find.text('2. Nível de ansiedade'), findsOneWidget);
      expect(find.text('3. Nível de estresse e rotina'), findsOneWidget);

      // 2. Simulate Burnout button switches header pill to Alerta de Exaustão
      await tester.tap(find.text('Simular Exaustão'));
      await tester.pumpAndSettle();
      expect(find.text('Alerta de Exaustão'), findsOneWidget);

      // 3. Análise IA tab
      await tester.tap(find.text('Análise IA'));
      await tester.pumpAndSettle();
      expect(find.text('Índice Preventivo de Sobrecarga'), findsOneWidget);
      expect(find.text('Ansiedade Média'), findsOneWidget);
      expect(find.text('Evolução: Estresse, Ansiedade e Sono'), findsOneWidget);
      expect(find.text('Padrões Comportamentais'), findsOneWidget);

      // 4. Autocuidado tab: Cyclic Sigh + Grounding + Breathing + 2-min Active Break + CVV Support
      await tester.tap(find.text('Autocuidado'));
      await tester.pumpAndSettle();
      expect(find.text('Suspiro Cíclico'), findsOneWidget);
      expect(find.text('Ancoragem 5-4-3-2-1'), findsOneWidget);
      expect(find.text('Respiração Guiada'), findsOneWidget);
      expect(find.text('Prioritário Hoje'), findsOneWidget);

      final calm478 = find.text('Calma 4-7-8');
      await tester.ensureVisible(calm478);
      await tester.tap(calm478);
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

  testWidgets(
    'AuthView renders PT-BR errors, forgot password, and detects repeated signup on compact viewport',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeAuth = _FakeAuthService();
      final vm = AuthViewModel(authService: fakeAuth);
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AuthView(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bem-Estar ao Seu Ritmo'), findsOneWidget);
      expect(find.text('Esqueci minha senha'), findsOneWidget);

      // Trigger invalid credentials -> translated to clean PT-BR
      await tester.enterText(
        find.widgetWithText(TextField, 'E-mail'),
        'teste@pulsecare.app',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Senha'),
        '123456',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);

      // Trigger forgot password flow
      await tester.tap(find.text('Esqueci minha senha'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Enviamos um link de recuperação de senha para o seu e-mail.',
        ),
        findsOneWidget,
      );

      // Switch to Sign Up and trigger repeated signup (empty identities)
      await tester.tap(find.text('Ainda não tem conta? Cadastre-se'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cadastrar'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Este e-mail já possui cadastro. Faça login ou toque em "Esqueci minha senha".',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Deleting today check-in restores Sleep card and sleep slider clamps quality',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeRepo = _FakeWellnessRepository();
      await tester.pumpWidget(PulseCareApp(repositoryOverride: fakeRepo));
      await tester.pumpAndSettle();

      // Drag sleep slider (first Slider in CheckInTab) all the way left to 3.0h
      final sleepSlider = find.byType(Slider).first;
      await tester.ensureVisible(sleepSlider);
      final sliderTopLeft = tester.getTopLeft(sleepSlider);
      final sliderHeight = tester.getSize(sleepSlider).height;
      await tester.tapAt(
        Offset(sliderTopLeft.dx + 4, sliderTopLeft.dy + sliderHeight / 2),
      );
      await tester.pumpAndSettle();

      expect(find.text('3.0h'), findsOneWidget);
      expect(find.text('Qualidade: Ruim'), findsOneWidget);
      expect(
        find.text('Com menos de 4,5h de sono, apenas "Ruim" fica disponível.'),
        findsOneWidget,
      );

      // Submit today's check-in -> Sleep card hides
      final submitBtn = find.text('Registrar Check-in Diário');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(find.text('2. Sono na última noite'), findsNothing);

      // Navigate to Histórico and delete today's check-in (first delete button)
      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();

      // Return to Check-in -> Sleep card must be visible again!
      await tester.tap(find.text('Check-in'));
      await tester.pumpAndSettle();
      expect(find.text('2. Sono na última noite'), findsOneWidget);
    },
  );
}

class _FakeAuthService implements SupabaseWellnessService {
  @override
  User? get currentUser => null;

  @override
  Future<void> signIn({required String email, required String password}) async {
    throw const AuthException(
      'Invalid login credentials',
      code: 'invalid_credentials',
    );
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    return AuthResponse(
      user: User(
        id: 'existing-id',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-12-04T21:19:41Z',
        identities: const <UserIdentity>[],
      ),
    );
  }

  @override
  Future<void> resetPassword({required String email}) async {}

  @override
  Future<void> resendSignupConfirmation({required String email}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
