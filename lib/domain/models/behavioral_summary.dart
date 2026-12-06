import 'ai_insight.dart';

/// Deterministic summary of the latest 7 check-ins (Burnout Risk Index 0–100%).
class BehavioralSummary {
  const BehavioralSummary({
    required this.totalCheckIns,
    required this.avgMood,
    required this.avgSleepHours,
    required this.avgStress,
    required this.avgAnxiety,
    required this.riskScore,
    required this.riskLevel,
    required this.highStressStreak,
    required this.highAnxietyDays,
    required this.shortSleepDays,
    required this.highStressShortSleepDays,
    required this.studyOrWorkDays,
  });

  const BehavioralSummary.empty()
    : totalCheckIns = 0,
      avgMood = 0,
      avgSleepHours = 0,
      avgStress = 0,
      avgAnxiety = 0,
      riskScore = 8,
      riskLevel = RiskLevel.low,
      highStressStreak = 0,
      highAnxietyDays = 0,
      shortSleepDays = 0,
      highStressShortSleepDays = 0,
      studyOrWorkDays = 0;

  final int totalCheckIns;
  final double avgMood;
  final double avgSleepHours;
  final double avgStress;
  final double avgAnxiety;
  final int riskScore;
  final RiskLevel riskLevel;
  final int highStressStreak;
  final int highAnxietyDays;
  final int shortSleepDays;
  final int highStressShortSleepDays;
  final int studyOrWorkDays;
}
