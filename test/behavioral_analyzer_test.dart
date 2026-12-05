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
    });
  });
}
