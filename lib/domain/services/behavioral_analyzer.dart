import 'dart:math' as math;

import '../models/ai_insight.dart';
import '../models/behavioral_summary.dart';
import '../models/check_in.dart';

/// Pure deterministic analyzer for check-in trends and offline fallback insights.
class BehavioralAnalyzer {
  const BehavioralAnalyzer._();

  /// Computes rolling averages (last 7 check-ins), Burnout Risk Index (8..100%),
  /// and behavioral correlations matching the PulseCare model.
  static BehavioralSummary summarize(List<CheckIn> checkIns) {
    if (checkIns.isEmpty) {
      return const BehavioralSummary.empty();
    }

    final sorted = List<CheckIn>.from(checkIns)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final recent = sorted.take(7).toList();

    var moodSum = 0;
    var sleepSum = 0.0;
    var stressSum = 0;
    var highStressStreak = 0;
    var streakActive = true;
    var shortSleepDays = 0;
    var highStressShortSleepDays = 0;
    var studyOrWorkDays = 0;

    for (final entry in recent) {
      moodSum += entry.mood;
      sleepSum += entry.sleepHours;
      stressSum += entry.stressLevel;

      if (streakActive && entry.stressLevel >= 7) {
        highStressStreak += 1;
      } else {
        streakActive = false;
      }

      if (entry.sleepHours < 6.5) {
        shortSleepDays += 1;
        if (entry.stressLevel >= 6) {
          highStressShortSleepDays += 1;
        }
      }

      final hasAcademicOrWork = entry.tags.any(
        (tag) =>
            tag.contains('Faculdade') ||
            tag.contains('TCC') ||
            tag.contains('Trabalho') ||
            tag.contains('Provas'),
      );
      if (hasAcademicOrWork) {
        studyOrWorkDays += 1;
      }
    }

    final count = recent.length;
    final avgMood = moodSum / count;
    final avgSleep = sleepSum / count;
    final avgStress = stressSum / count;

    final stressFactor = (avgStress / 10) * 45;
    final moodFactor = ((5 - avgMood) / 4) * 30;
    final sleepDeficit = math.max(0.0, (7.5 - avgSleep) / 4.5) * 25;
    final riskScore = (stressFactor + moodFactor + sleepDeficit).round().clamp(
      8,
      100,
    );

    return BehavioralSummary(
      totalCheckIns: count,
      avgMood: double.parse(avgMood.toStringAsFixed(1)),
      avgSleepHours: double.parse(avgSleep.toStringAsFixed(1)),
      avgStress: double.parse(avgStress.toStringAsFixed(1)),
      riskScore: riskScore,
      riskLevel: RiskLevel.fromScore(riskScore),
      highStressStreak: highStressStreak,
      shortSleepDays: shortSleepDays,
      highStressShortSleepDays: highStressShortSleepDays,
      studyOrWorkDays: studyOrWorkDays,
    );
  }

  /// Generates a supportive local insight when Gemini is offline or unconfigured.
  static AiInsight buildOfflineInsight(List<CheckIn> checkIns) {
    final summary = summarize(checkIns);
    final latest = checkIns.isEmpty
        ? null
        : (List<CheckIn>.from(
            checkIns,
          )..sort((a, b) => b.createdAt.compareTo(a.createdAt))).first;

    final patterns = <String>[
      if (summary.shortSleepDays > 0)
        '🌙 Correlação Sono × Estresse: em ${summary.highStressShortSleepDays} de ${summary.shortSleepDays} dias com menos de 6,5h de sono, seu estresse ficou em 6/10 ou mais.'
      else
        '🌙 Consistência do Sono: você manteve média de ${summary.avgSleepHours.toStringAsFixed(1)}h por noite nos últimos registros, protegendo sua estabilidade emocional.',
      '📚 Carga de Rotina: ${summary.studyOrWorkDays} dos últimos ${summary.totalCheckIns} registros envolveram demandas acadêmicas ou profissionais. Pausas de 2 min reduzem a fadiga cognitiva.',
      if (summary.riskLevel == RiskLevel.high)
        '🚨 Sinal Preventivo: acúmulo de dias consecutivos com baixa recuperação detectado (índice ${summary.riskScore}%).',
    ];

    switch (summary.riskLevel) {
      case RiskLevel.high:
        return AiInsight(
          id: 'local-${DateTime.now().millisecondsSinceEpoch}',
          checkInId: latest?.id,
          riskLevel: RiskLevel.high,
          riskScore: summary.riskScore,
          headline: 'Tendência de sobrecarga acumulada',
          summary:
              'Tendência persistente de estresse elevado (${summary.avgStress}/10) e recuperação insuficiente de sono (${summary.avgSleepHours}h). Priorize micro-pausas hoje e considere acionar sua rede de apoio.',
          detectedPatterns: patterns,
          recommendations: const [
            PreventiveRecommendation(
              title: 'Respiração Calma 4-7-8',
              description: 'Faça 3 ciclos completos antes de dormir ou entre blocos intensos para baixar a tensão.',
              category: RecommendationCategory.breathing,
              durationMinutes: 2,
            ),
            PreventiveRecommendation(
              title: 'Pausa Ativa de 2 Minutos',
              description: 'Solte ombros, pescoço e afaste-se das telas por alguns instantes agora.',
              category: RecommendationCategory.pause,
              durationMinutes: 2,
            ),
            PreventiveRecommendation(
              title: 'Acionar rede de apoio ou psicólogo',
              description: 'Se o cansaço persistir por mais de duas semanas, converse com o núcleo psicopedagógico da sua faculdade ou ligue 188 (CVV).',
              category: RecommendationCategory.support,
              durationMinutes: 5,
            ),
          ],
          seekProfessionalHelp: true,
          model: 'local-heuristic',
          createdAt: DateTime.now(),
          isLocalFallback: true,
        );

      case RiskLevel.moderate:
        return AiInsight(
          id: 'local-${DateTime.now().millisecondsSinceEpoch}',
          checkInId: latest?.id,
          riskLevel: RiskLevel.moderate,
          riskScore: summary.riskScore,
          headline: 'Oscilações pedindo ajustes de ritmo',
          summary:
              'Oscilações recentes de sono (${summary.avgSleepHours}h) e estresse (${summary.avgStress}/10) indicam acúmulo gradual de cansaço. Pequenos ajustes de ritmo hoje evitam sobrecarga maior.',
          detectedPatterns: patterns,
          recommendations: const [
            PreventiveRecommendation(
              title: 'Pausa Ativa de 2 Minutos',
              description: 'Faça a sequência guiada de 4 alongamentos entre estudo e trabalho.',
              category: RecommendationCategory.pause,
              durationMinutes: 2,
            ),
            PreventiveRecommendation(
              title: 'Desacelerar 30 min antes de dormir',
              description: 'Reduza luz de telas e anote as pendências de amanhã fora da cama.',
              category: RecommendationCategory.sleep,
              durationMinutes: 5,
            ),
          ],
          seekProfessionalHelp: false,
          model: 'local-heuristic',
          createdAt: DateTime.now(),
          isLocalFallback: true,
        );

      case RiskLevel.low:
        return AiInsight(
          id: 'local-${DateTime.now().millisecondsSinceEpoch}',
          checkInId: latest?.id,
          riskLevel: RiskLevel.low,
          riskScore: summary.riskScore,
          headline: 'Bom equilíbrio entre demandas e descanso',
          summary:
              'Seus indicadores mostram bom equilíbrio entre demandas e recuperação (sono médio de ${summary.avgSleepHours}h e estresse em ${summary.avgStress}/10). Continue registrando diariamente.',
          detectedPatterns: patterns,
          recommendations: const [
            PreventiveRecommendation(
              title: 'Respiração Foco 4-4-4',
              description: 'Use 1 minuto antes das tarefas principais para manter a clareza mental.',
              category: RecommendationCategory.breathing,
              durationMinutes: 1,
            ),
            PreventiveRecommendation(
              title: 'Manter micro-pausas preventivas',
              description: 'Mesmo em dias equilibrados, pequenas pausas preservam sua energia ao longo da semana.',
              category: RecommendationCategory.reflection,
              durationMinutes: 2,
            ),
          ],
          seekProfessionalHelp: false,
          model: 'local-heuristic',
          createdAt: DateTime.now(),
          isLocalFallback: true,
        );
    }
  }
}
