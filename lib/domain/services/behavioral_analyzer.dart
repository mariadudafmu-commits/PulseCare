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
    var stressSum = 0;
    var anxietySum = 0;
    var highStressStreak = 0;
    var highAnxietyDays = 0;
    var streakActive = true;
    var shortSleepDays = 0;
    var highStressShortSleepDays = 0;
    var studyOrWorkDays = 0;

    for (final entry in recent) {
      moodSum += entry.mood;
      stressSum += entry.stressLevel;
      anxietySum += entry.anxietyLevel;

      if (streakActive && entry.stressLevel >= 7) {
        highStressStreak += 1;
      } else {
        streakActive = false;
      }

      if (entry.anxietyLevel >= 7) {
        highAnxietyDays += 1;
      }

      final hasAcademicOrWork = entry.tags.any(
        (tag) =>
            tag.contains('Faculdade') ||
            tag.contains('TCC') ||
            tag.contains('Trabalho') ||
            tag.contains('Reunião') ||
            tag.contains('Provas'),
      );
      if (hasAcademicOrWork) {
        studyOrWorkDays += 1;
      }
    }

    final sleepEntries = recent.where((entry) => entry.sleepLogged).toList();
    final sleepSource = sleepEntries.isNotEmpty ? sleepEntries : recent;
    var sleepSum = 0.0;
    for (final entry in sleepSource) {
      sleepSum += entry.sleepHours;
      if (entry.sleepHours < 6.5) {
        shortSleepDays += 1;
        if (entry.stressLevel >= 6 || entry.anxietyLevel >= 6) {
          highStressShortSleepDays += 1;
        }
      }
    }

    final count = recent.length;
    final avgMood = moodSum / count;
    final avgSleep = sleepSum / sleepSource.length;
    final avgStress = stressSum / count;
    final avgAnxiety = anxietySum / count;

    final stressFactor = (avgStress / 10) * 28;
    final anxietyFactor = (avgAnxiety / 10) * 22;
    final moodFactor = ((5 - avgMood) / 4) * 25;
    final sleepDeficit = math.max(0.0, (7.5 - avgSleep) / 4.5) * 25;
    var riskScore =
        (stressFactor + anxietyFactor + moodFactor + sleepDeficit)
            .round()
            .clamp(8, 100);

    final latest = recent.first;
    if (latest.anxietyLevel >= 9 && latest.stressLevel >= 9) {
      riskScore = math.max(riskScore, 68);
    } else if (latest.anxietyLevel >= 8 || latest.stressLevel >= 8) {
      riskScore = math.max(riskScore, 45);
    }

    return BehavioralSummary(
      totalCheckIns: count,
      avgMood: double.parse(avgMood.toStringAsFixed(1)),
      avgSleepHours: double.parse(avgSleep.toStringAsFixed(1)),
      avgStress: double.parse(avgStress.toStringAsFixed(1)),
      avgAnxiety: double.parse(avgAnxiety.toStringAsFixed(1)),
      riskScore: riskScore,
      riskLevel: RiskLevel.fromScore(riskScore),
      highStressStreak: highStressStreak,
      highAnxietyDays: highAnxietyDays,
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

    final isAnticipatoryAnxiety =
        latest != null && latest.anxietyLevel >= 7 && latest.stressLevel <= 5;
    final isDualOverload =
        latest != null && latest.anxietyLevel >= 7 && latest.stressLevel >= 7;
    final isSilentLowMood =
        latest != null &&
        latest.mood <= 2 &&
        latest.stressLevel <= 5 &&
        latest.anxietyLevel <= 5;

    final patterns = <String>[
      if (isAnticipatoryAnxiety)
        '⚡ Ansiedade Antecipatória: sua ansiedade está elevada (${latest.anxietyLevel}/10) mesmo com estresse controlado (${latest.stressLevel}/10) — comum antes de reuniões, provas ou eventos importantes.',
      if (isDualOverload)
        '🔥 Sobrecarga Dupla: pressão alta na rotina (${latest.stressLevel}/10) somada à mente acelerada (${latest.anxietyLevel}/10) aumenta o desgaste físico e mental.',
      if (isSilentLowMood)
        '🫧 Cansaço Silencioso: seu humor caiu (${latest.moodLabel}) mesmo sem pico agudo de estresse ou ansiedade — sinal de fadiga emocional acumulada.',
      if (summary.shortSleepDays > 0)
        '🌙 Correlação Sono × Estresse/Ansiedade: em ${summary.highStressShortSleepDays} de ${summary.shortSleepDays} noites com menos de 6,5h de sono, seu estresse ou ansiedade ficou em 6/10 ou mais.'
      else
        '🌙 Consistência do Sono: você manteve média de ${summary.avgSleepHours.toStringAsFixed(1)}h por noite nos últimos registros, protegendo sua estabilidade emocional.',
      '📚 Carga de Rotina: ${summary.studyOrWorkDays} dos últimos ${summary.totalCheckIns} registros envolveram demandas acadêmicas ou profissionais. Pausas de 2 min reduzem a fadiga cognitiva.',
      if (summary.riskLevel == RiskLevel.high)
        '🚨 Sinal Preventivo: acúmulo de dias consecutivos com baixa recuperação detectado (índice ${summary.riskScore}%).',
    ];

    if (summary.riskLevel == RiskLevel.high) {
      return AiInsight(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        checkInId: latest?.id,
        riskLevel: RiskLevel.high,
        riskScore: summary.riskScore,
        headline: isDualOverload
            ? 'Sobrecarga intensa de estresse e ansiedade'
            : 'Tendência de sobrecarga acumulada',
        summary:
            'Tendência persistente de pressão elevada (estresse ${summary.avgStress}/10, ansiedade ${summary.avgAnxiety}/10) e recuperação insuficiente de sono (${summary.avgSleepHours}h). Priorize micro-pausas hoje e considere acionar sua rede de apoio.',
        detectedPatterns: patterns,
        recommendations: const [
          PreventiveRecommendation(
            title: 'Respiração Calma 4-7-8',
            description:
                'Faça 3 ciclos completos para desacelerar a frequência cardíaca e reduzir a hiperativação.',
            category: RecommendationCategory.breathing,
            durationMinutes: 2,
          ),
          PreventiveRecommendation(
            title: 'Pausa Ativa de 2 Minutos',
            description:
                'Solte ombros, pescoço e afaste-se das telas por alguns instantes agora.',
            category: RecommendationCategory.pause,
            durationMinutes: 2,
          ),
          PreventiveRecommendation(
            title: 'Acionar rede de apoio ou psicólogo',
            description:
                'Se o cansaço persistir por mais de duas semanas, converse com o núcleo psicopedagógico da sua faculdade ou ligue 188 (CVV).',
            category: RecommendationCategory.support,
            durationMinutes: 5,
          ),
        ],
        seekProfessionalHelp: true,
        model: 'local-heuristic',
        createdAt: DateTime.now(),
        isLocalFallback: true,
      );
    }

    if (isAnticipatoryAnxiety) {
      return AiInsight(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        checkInId: latest.id,
        riskLevel: summary.riskLevel == RiskLevel.low
            ? RiskLevel.moderate
            : summary.riskLevel,
        riskScore: summary.riskScore,
        headline: 'Mente acelerada pedindo ancoragem',
        summary:
            'Mesmo com o estresse da rotina sob controle (${latest.stressLevel}/10), sua ansiedade está em ${latest.anxietyLevel}/10. Uma micro-intervenção rápida ajuda a trazer o foco de volta para o presente antes do próximo compromisso.',
        detectedPatterns: patterns,
        recommendations: const [
          PreventiveRecommendation(
            title: 'Suspiro Cíclico',
            description:
                'Duas inspirações pelo nariz e uma expiração longa pela boca por 2 minutos para acalmar o corpo antes do compromisso.',
            category: RecommendationCategory.breathing,
            durationMinutes: 2,
          ),
          PreventiveRecommendation(
            title: 'Ancoragem 5-4-3-2-1',
            description:
                'Use os 5 sentidos para trazer a mente de volta ao presente quando os pensamentos acelerarem.',
            category: RecommendationCategory.reflection,
            durationMinutes: 3,
          ),
        ],
        seekProfessionalHelp: false,
        model: 'local-heuristic',
        createdAt: DateTime.now(),
        isLocalFallback: true,
      );
    }

    if (summary.riskLevel == RiskLevel.moderate) {
      return AiInsight(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        checkInId: latest?.id,
        riskLevel: RiskLevel.moderate,
        riskScore: summary.riskScore,
        headline: 'Oscilações pedindo ajustes de ritmo',
        summary:
            'Oscilações recentes de sono (${summary.avgSleepHours}h), estresse (${summary.avgStress}/10) e ansiedade (${summary.avgAnxiety}/10) indicam acúmulo gradual de cansaço. Pequenos ajustes de ritmo hoje evitam sobrecarga maior.',
        detectedPatterns: patterns,
        recommendations: const [
          PreventiveRecommendation(
            title: 'Pausa Ativa de 2 Minutos',
            description:
                'Faça a sequência guiada de 4 alongamentos entre estudo e trabalho.',
            category: RecommendationCategory.pause,
            durationMinutes: 2,
          ),
          PreventiveRecommendation(
            title: 'Desacelerar 30 min antes de dormir',
            description:
                'Reduza luz de telas e anote as pendências de amanhã fora da cama.',
            category: RecommendationCategory.sleep,
            durationMinutes: 5,
          ),
        ],
        seekProfessionalHelp: false,
        model: 'local-heuristic',
        createdAt: DateTime.now(),
        isLocalFallback: true,
      );
    }

    return AiInsight(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      checkInId: latest?.id,
      riskLevel: RiskLevel.low,
      riskScore: summary.riskScore,
      headline: isSilentLowMood
          ? 'Dia mais baixo pedindo leveza'
          : 'Bom equilíbrio entre demandas e descanso',
      summary: isSilentLowMood
          ? 'Seu estresse (${summary.avgStress}/10) e ansiedade (${summary.avgAnxiety}/10) estão sob controle, mas o humor baixo pede uma pausa gentil e menos autocobrança hoje.'
          : 'Seus indicadores mostram bom equilíbrio entre demandas e recuperação (sono médio de ${summary.avgSleepHours}h, estresse ${summary.avgStress}/10 e ansiedade ${summary.avgAnxiety}/10). Continue registrando diariamente.',
      detectedPatterns: patterns,
      recommendations: const [
        PreventiveRecommendation(
          title: 'Respiração Foco 4-4-4',
          description:
              'Use 1 minuto antes das tarefas principais para manter a clareza mental.',
          category: RecommendationCategory.breathing,
          durationMinutes: 1,
        ),
        PreventiveRecommendation(
          title: 'Manter micro-pausas preventivas',
          description:
              'Mesmo em dias equilibrados, pequenas pausas preservam sua energia ao longo da semana.',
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
