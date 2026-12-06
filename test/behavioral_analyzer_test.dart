import 'package:flutter_test/flutter_test.dart';
import 'package:pulsecare/domain/models/ai_insight.dart';
import 'package:pulsecare/domain/models/check_in.dart';
import 'package:pulsecare/domain/services/behavioral_analyzer.dart';

void main() {
  group('BehavioralAnalyzer & CheckIn QA', () {
    test('returns empty summary when there are no check-ins', () {
      final summary = BehavioralAnalyzer.summarize(const []);

      expect(summary.totalCheckIns, 0);
      expect(summary.avgMood, 0);
      expect(summary.riskScore, 8);
      expect(summary.riskLevel, RiskLevel.low);
    });

    test('computes high risk (>= 65%) for burnout pattern', () {
      final now = DateTime(2026, 12, 3, 18);
      final burnout = [
        CheckIn(
          id: '1',
          mood: 1,
          sleepHours: 4.5,
          sleepQuality: SleepQuality.poor,
          stressLevel: 9,
          tags: const ['Trabalho', 'Provas / Prazos'],
          createdAt: now,
        ),
        CheckIn(
          id: '2',
          mood: 2,
          sleepHours: 5.0,
          sleepQuality: SleepQuality.poor,
          stressLevel: 9,
          tags: const ['Faculdade / TCC'],
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        CheckIn(
          id: '3',
          mood: 2,
          sleepHours: 5.0,
          sleepQuality: SleepQuality.poor,
          stressLevel: 8,
          tags: const ['Trabalho'],
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ];

      final summary = BehavioralAnalyzer.summarize(burnout);
      final insight = BehavioralAnalyzer.buildOfflineInsight(burnout);

      expect(summary.riskScore, greaterThanOrEqualTo(65));
      expect(summary.riskLevel, RiskLevel.high);
      expect(summary.highStressStreak, 3);
      expect(summary.shortSleepDays, 3);
      expect(insight.riskLevel, RiskLevel.high);
      expect(insight.seekProfessionalHelp, isTrue);
      expect(insight.recommendations, isNotEmpty);
    });

    test('computes low risk (< 42%) for balanced routine', () {
      final now = DateTime(2026, 12, 3, 18);
      final balanced = [
        CheckIn(
          id: '1',
          mood: 4,
          sleepHours: 7.5,
          sleepQuality: SleepQuality.good,
          stressLevel: 3,
          tags: const ['Exercício', 'Pausa / Lazer'],
          createdAt: now,
        ),
        CheckIn(
          id: '2',
          mood: 5,
          sleepHours: 8.0,
          sleepQuality: SleepQuality.restorative,
          stressLevel: 2,
          tags: const ['Pausa / Lazer'],
          createdAt: now.subtract(const Duration(days: 1)),
        ),
      ];

      final summary = BehavioralAnalyzer.summarize(balanced);
      final insight = BehavioralAnalyzer.buildOfflineInsight(balanced);

      expect(summary.riskScore, lessThan(42));
      expect(summary.riskLevel, RiskLevel.low);
      expect(insight.seekProfessionalHelp, isFalse);
    });

    test('parses legacy v1 numeric sleep_quality safely', () {
      final legacy = CheckIn.fromJson({
        'id': 'legacy-1',
        'mood': 4,
        'sleep_quality': 2,
        'stress_level': 5,
        'created_at': '2026-12-03T12:00:00.000',
      });

      expect(legacy.sleepHours, 7.0);
      expect(legacy.sleepQuality, SleepQuality.regular);
      expect(legacy.stressLevel, 5);
      expect(legacy.anxietyLevel, 4);
      expect(legacy.sleepLogged, isTrue);
    });

    test('restricts SleepQuality options realistically based on sleep hours', () {
      expect(SleepQuality.allowedForHours(3.0), [SleepQuality.poor]);
      expect(
        SleepQuality.clampForHours(SleepQuality.restorative, 3.0),
        SleepQuality.poor,
      );

      expect(SleepQuality.allowedForHours(5.0), [
        SleepQuality.poor,
        SleepQuality.regular,
      ]);
      expect(
        SleepQuality.clampForHours(SleepQuality.good, 5.0),
        SleepQuality.regular,
      );

      expect(SleepQuality.allowedForHours(6.5), [
        SleepQuality.poor,
        SleepQuality.regular,
        SleepQuality.good,
      ]);
      expect(
        SleepQuality.clampForHours(SleepQuality.restorative, 6.5),
        SleepQuality.good,
      );

      expect(SleepQuality.allowedForHours(8.0), SleepQuality.values);
      expect(
        SleepQuality.clampForHours(SleepQuality.restorative, 8.0),
        SleepQuality.restorative,
      );

      expect(SleepQuality.allowedForHours(11.5), [
        SleepQuality.poor,
        SleepQuality.regular,
        SleepQuality.good,
      ]);
      expect(
        SleepQuality.clampForHours(SleepQuality.restorative, 11.5),
        SleepQuality.good,
      );
    });

    test('detects anticipatory anxiety when anxiety is high and stress is low', () {
      final now = DateTime(2026, 12, 6, 9);
      final checkIns = [
        CheckIn(
          id: 'anx-1',
          mood: 3,
          sleepHours: 7.5,
          sleepQuality: SleepQuality.good,
          stressLevel: 2,
          anxietyLevel: 9,
          tags: const ['Reunião / Apresentação'],
          createdAt: now,
        ),
      ];

      final summary = BehavioralAnalyzer.summarize(checkIns);
      final insight = BehavioralAnalyzer.buildOfflineInsight(checkIns);

      expect(summary.avgAnxiety, 9.0);
      expect(summary.highAnxietyDays, 1);
      expect(
        insight.detectedPatterns.any((p) => p.contains('Ansiedade Antecipatória')),
        isTrue,
      );
      expect(insight.headline, 'Mente acelerada pedindo ancoragem');
    });

    test('deduplicates sleep averages when multiple check-ins happen on the same day', () {
      final morning = DateTime(2026, 12, 6, 8);
      final night = DateTime(2026, 12, 6, 21);
      final yesterday = DateTime(2026, 12, 5, 9);

      final checkIns = [
        CheckIn(
          id: 'c3',
          mood: 3,
          sleepHours: 5.0,
          sleepQuality: SleepQuality.poor,
          stressLevel: 6,
          anxietyLevel: 5,
          sleepLogged: false,
          createdAt: night,
        ),
        CheckIn(
          id: 'c2',
          mood: 3,
          sleepHours: 5.0,
          sleepQuality: SleepQuality.poor,
          stressLevel: 5,
          anxietyLevel: 6,
          sleepLogged: true,
          createdAt: morning,
        ),
        CheckIn(
          id: 'c1',
          mood: 4,
          sleepHours: 9.0,
          sleepQuality: SleepQuality.restorative,
          stressLevel: 3,
          anxietyLevel: 2,
          sleepLogged: true,
          createdAt: yesterday,
        ),
      ];

      final summary = BehavioralAnalyzer.summarize(checkIns);
      // Average of logged nights: (5.0 + 9.0) / 2 = 7.0 (not (5+5+9)/3 = 6.3)
      expect(summary.avgSleepHours, 7.0);
      expect(summary.shortSleepDays, 1);
    });
  });
}
