import '../../domain/models/ai_insight.dart';
import '../../domain/models/check_in.dart';
import '../../domain/services/behavioral_analyzer.dart';
import '../services/gemini_direct_service.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_wellness_service.dart';

class CheckInSubmissionResult {
  const CheckInSubmissionResult({
    required this.checkIn,
    required this.insight,
    this.aiWarning,
  });

  final CheckIn checkIn;
  final AiInsight insight;
  final String? aiWarning;
}

/// Single source of truth for check-ins and AI insights.
abstract class WellnessRepository {
  bool get isCloudConnected;
  bool get isGeminiEnabled;

  Future<List<CheckIn>> getCheckIns();

  Future<AiInsight?> getLatestInsight();

  Future<CheckInSubmissionResult> submitCheckIn({
    required int mood,
    required double sleepHours,
    required SleepQuality sleepQuality,
    required int stressLevel,
    int anxietyLevel = 4,
    bool sleepLogged = true,
    String? note,
    List<String> tags,
  });

  Future<void> deleteCheckIn(String checkInId);

  Future<AiInsight> refreshAiInsight(List<CheckIn> checkIns);

  Future<List<CheckIn>> simulateBurnout();

  Future<List<CheckIn>> restoreDemoBaseline();
}

/// Cloud-backed repository using Supabase Postgres + Gemini (Edge Function with
/// optional direct Gemini dev fallback when configured in `env.json`).
class SupabaseWellnessRepository implements WellnessRepository {
  SupabaseWellnessRepository({required this._service, this._directGemini});

  final SupabaseWellnessService _service;
  final GeminiDirectService? _directGemini;

  @override
  bool get isCloudConnected => true;

  @override
  bool get isGeminiEnabled => true;

  @override
  Future<List<CheckIn>> getCheckIns() => _service.fetchCheckIns();

  @override
  Future<AiInsight?> getLatestInsight() => _service.fetchLatestInsight();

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
    final created = await _service.insertCheckIn(
      mood: mood,
      sleepHours: sleepHours,
      sleepQuality: sleepQuality,
      stressLevel: stressLevel,
      anxietyLevel: anxietyLevel,
      sleepLogged: sleepLogged,
      note: note,
      tags: tags,
    );

    try {
      final insight = await _service.invokeAnalyzeCheckIn(created.id);
      return CheckInSubmissionResult(checkIn: created, insight: insight);
    } catch (edgeError) {
      final all = await _service.fetchCheckIns();
      final direct = _directGemini;
      if (direct != null && direct.isConfigured) {
        try {
          final generated = await direct.analyzeCheckIns(
            all,
            checkInId: created.id,
          );
          final saved = await _service.saveInsight(generated);
          return CheckInSubmissionResult(checkIn: created, insight: saved);
        } catch (directError) {
          final fallback = BehavioralAnalyzer.buildOfflineInsight(all);
          return CheckInSubmissionResult(
            checkIn: created,
            insight: fallback,
            aiWarning:
                'Check-in salvo no Supabase, mas o Gemini falhou ($directError). Exibindo análise local.',
          );
        }
      }

      final fallback = BehavioralAnalyzer.buildOfflineInsight(all);
      return CheckInSubmissionResult(
        checkIn: created,
        insight: fallback,
        aiWarning:
            'Check-in salvo no Supabase, mas a Edge Function falhou ($edgeError). Exibindo análise local.',
      );
    }
  }

  @override
  Future<void> deleteCheckIn(String checkInId) =>
      _service.deleteCheckIn(checkInId);

  @override
  Future<AiInsight> refreshAiInsight(List<CheckIn> checkIns) async {
    if (checkIns.isEmpty) {
      return BehavioralAnalyzer.buildOfflineInsight(checkIns);
    }

    try {
      return await _service.invokeAnalyzeCheckIn(checkIns.first.id);
    } catch (_) {
      final direct = _directGemini;
      if (direct != null && direct.isConfigured) {
        final generated = await direct.analyzeCheckIns(
          checkIns,
          checkInId: checkIns.first.id,
        );
        return _service.saveInsight(generated);
      }
      rethrow;
    }
  }

  @override
  Future<List<CheckIn>> simulateBurnout() => _service.fetchCheckIns();

  @override
  Future<List<CheckIn>> restoreDemoBaseline() => _service.fetchCheckIns();
}

/// Local prototype repository with 7-day baseline & burnout simulation.
/// Automatically uses real Gemini AI if `GEMINI_API_KEY` is provided in `env.json`.
class LocalWellnessRepository implements WellnessRepository {
  LocalWellnessRepository({required this._storage, this._directGemini});

  final LocalStorageService _storage;
  final GeminiDirectService? _directGemini;

  @override
  bool get isCloudConnected => false;

  @override
  bool get isGeminiEnabled => _directGemini?.isConfigured ?? false;

  @override
  Future<List<CheckIn>> getCheckIns() async {
    final stored = await _storage.loadCheckIns();
    if (stored != null && stored.isNotEmpty) {
      return stored;
    }
    return restoreDemoBaseline();
  }

  @override
  Future<AiInsight?> getLatestInsight() => _storage.loadLatestInsight();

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
    final existing = await getCheckIns();
    final created = CheckIn(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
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

    final updated = [created, ...existing];
    await _storage.saveCheckIns(updated);

    final direct = _directGemini;
    if (direct != null && direct.isConfigured) {
      try {
        final aiInsight = await direct.analyzeCheckIns(
          updated,
          checkInId: created.id,
        );
        await _storage.saveLatestInsight(aiInsight);
        return CheckInSubmissionResult(checkIn: created, insight: aiInsight);
      } catch (error) {
        final fallback = BehavioralAnalyzer.buildOfflineInsight(updated);
        await _storage.saveLatestInsight(fallback);
        return CheckInSubmissionResult(
          checkIn: created,
          insight: fallback,
          aiWarning:
              'Gemini indisponível no momento ($error). Análise local exibida.',
        );
      }
    }

    final insight = BehavioralAnalyzer.buildOfflineInsight(updated);
    await _storage.saveLatestInsight(insight);
    return CheckInSubmissionResult(checkIn: created, insight: insight);
  }

  @override
  Future<void> deleteCheckIn(String checkInId) async {
    final existing = await getCheckIns();
    final updated = existing.where((e) => e.id != checkInId).toList();
    await _storage.saveCheckIns(updated);
    if (updated.isNotEmpty) {
      await _storage.saveLatestInsight(
        BehavioralAnalyzer.buildOfflineInsight(updated),
      );
    }
  }

  @override
  Future<AiInsight> refreshAiInsight(List<CheckIn> checkIns) async {
    final direct = _directGemini;
    if (direct != null && direct.isConfigured && checkIns.isNotEmpty) {
      final aiInsight = await direct.analyzeCheckIns(
        checkIns,
        checkInId: checkIns.first.id,
      );
      await _storage.saveLatestInsight(aiInsight);
      return aiInsight;
    }

    final insight = BehavioralAnalyzer.buildOfflineInsight(checkIns);
    await _storage.saveLatestInsight(insight);
    return insight;
  }

  @override
  Future<List<CheckIn>> simulateBurnout() async {
    final now = DateTime.now();
    final burnout = [
      CheckIn(
        id: 'burnout-7',
        mood: 2,
        sleepHours: 5.0,
        sleepQuality: SleepQuality.poor,
        stressLevel: 8,
        anxietyLevel: 9,
        tags: const ['Trabalho', 'Faculdade / TCC'],
        note: 'Precisando desacelerar.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      CheckIn(
        id: 'burnout-6',
        mood: 1,
        sleepHours: 4.5,
        sleepQuality: SleepQuality.poor,
        stressLevel: 9,
        anxietyLevel: 9,
        tags: const ['Trabalho', 'Provas / Prazos'],
        note: 'Exaustão mental.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      CheckIn(
        id: 'burnout-5',
        mood: 2,
        sleepHours: 5.0,
        sleepQuality: SleepQuality.poor,
        stressLevel: 9,
        anxietyLevel: 8,
        tags: const ['Provas / Prazos', 'Trabalho'],
        note: 'Muita pressão.',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      CheckIn(
        id: 'burnout-4',
        mood: 2,
        sleepHours: 5.5,
        sleepQuality: SleepQuality.regular,
        stressLevel: 8,
        anxietyLevel: 8,
        tags: const ['Faculdade / TCC'],
        note: 'Dificuldade para desligar.',
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      CheckIn(
        id: 'burnout-3',
        mood: 2,
        sleepHours: 5.0,
        sleepQuality: SleepQuality.poor,
        stressLevel: 8,
        anxietyLevel: 8,
        tags: const ['Provas / Prazos'],
        note: 'Cansaço acumulado.',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      CheckIn(
        id: 'burnout-2',
        mood: 3,
        sleepHours: 5.5,
        sleepQuality: SleepQuality.poor,
        stressLevel: 7,
        anxietyLevel: 7,
        tags: const ['Trabalho', 'Faculdade / TCC'],
        note: 'Dormi tarde estudando.',
        createdAt: now.subtract(const Duration(days: 6)),
      ),
      CheckIn(
        id: 'burnout-1',
        mood: 3,
        sleepHours: 6.0,
        sleepQuality: SleepQuality.regular,
        stressLevel: 6,
        anxietyLevel: 6,
        tags: const ['Trabalho'],
        note: 'Hora extra.',
        createdAt: now.subtract(const Duration(days: 7)),
      ),
    ];

    await _storage.saveCheckIns(burnout);
    await _storage.saveLatestInsight(
      BehavioralAnalyzer.buildOfflineInsight(burnout),
    );
    return burnout;
  }

  @override
  Future<List<CheckIn>> restoreDemoBaseline() async {
    final now = DateTime.now();
    final baseline = [
      CheckIn(
        id: 'base-7',
        mood: 4,
        sleepHours: 7.0,
        sleepQuality: SleepQuality.good,
        stressLevel: 5,
        anxietyLevel: 4,
        tags: const ['Faculdade / TCC', 'Trabalho'],
        note: 'Mantendo o ritmo com pausas.',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      CheckIn(
        id: 'base-6',
        mood: 3,
        sleepHours: 6.0,
        sleepQuality: SleepQuality.regular,
        stressLevel: 6,
        anxietyLevel: 5,
        tags: const ['Trabalho', 'Provas / Prazos'],
        note: 'Semana começou corrida.',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      CheckIn(
        id: 'base-5',
        mood: 4,
        sleepHours: 7.5,
        sleepQuality: SleepQuality.good,
        stressLevel: 3,
        anxietyLevel: 3,
        tags: const ['Pausa / Lazer', 'Exercício'],
        note: 'Energia renovada.',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      CheckIn(
        id: 'base-4',
        mood: 4,
        sleepHours: 8.0,
        sleepQuality: SleepQuality.restorative,
        stressLevel: 3,
        anxietyLevel: 2,
        tags: const ['Pausa / Lazer'],
        note: 'Bom descanso no fim de semana.',
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      CheckIn(
        id: 'base-3',
        mood: 3,
        sleepHours: 6.5,
        sleepQuality: SleepQuality.regular,
        stressLevel: 6,
        anxietyLevel: 5,
        tags: const ['Trabalho', 'Faculdade / TCC'],
        note: 'Entrega acumulada à noite.',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      CheckIn(
        id: 'base-2',
        mood: 4,
        sleepHours: 7.0,
        sleepQuality: SleepQuality.good,
        stressLevel: 4,
        anxietyLevel: 3,
        tags: const ['Trabalho'],
        note: 'Rotina tranquila.',
        createdAt: now.subtract(const Duration(days: 6)),
      ),
      CheckIn(
        id: 'base-1',
        mood: 4,
        sleepHours: 7.5,
        sleepQuality: SleepQuality.good,
        stressLevel: 4,
        anxietyLevel: 3,
        tags: const ['Faculdade / TCC', 'Exercício'],
        note: 'Dia produtivo nos estudos.',
        createdAt: now.subtract(const Duration(days: 7)),
      ),
    ];

    await _storage.saveCheckIns(baseline);
    await _storage.saveLatestInsight(
      BehavioralAnalyzer.buildOfflineInsight(baseline),
    );
    return baseline;
  }
}
