import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/ai_insight.dart';
import '../../../../domain/services/behavioral_analyzer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/trend_chart.dart';
import '../view_models/wellness_view_model.dart';

class InsightsTab extends StatelessWidget {
  const InsightsTab({
    super.key,
    required this.viewModel,
    required this.onOpenSelfCare,
  });

  final WellnessViewModel viewModel;
  final VoidCallback onOpenSelfCare;

  @override
  Widget build(BuildContext context) {
    if (viewModel.isLoading && viewModel.checkIns.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final summary = viewModel.summary;
    final insight =
        viewModel.latestInsight ??
        BehavioralAnalyzer.buildOfflineInsight(viewModel.checkIns);
    final displayRiskScore = insight.isLocalFallback
        ? summary.riskScore
        : insight.riskScore;
    final displayRiskLevel = RiskLevel.fromScore(displayRiskScore);
    final barColor = AppTheme.riskColor(displayRiskLevel);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Preventive Burnout Risk Meter + KPIs
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Índice Preventivo de Sobrecarga',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$displayRiskScore%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 10,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Color(0xFFE9DFFF)),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: (displayRiskScore / 100).clamp(
                              0.08,
                              1.0,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 350),
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    insight.summary,
                    style: const TextStyle(
                      fontSize: 12.8,
                      height: 1.45,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _KpiBox(
                          value: summary.avgMood.toStringAsFixed(1),
                          label: 'Humor Médio',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiBox(
                          value: '${summary.avgSleepHours.toStringAsFixed(1)}h',
                          label: 'Sono Médio',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _KpiBox(
                          value: summary.avgStress.toStringAsFixed(1),
                          label: 'Estresse Médio',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiBox(
                          value: summary.avgAnxiety.toStringAsFixed(1),
                          label: 'Ansiedade Média',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Interactive Stress vs Sleep Chart
          TrendChart(checkIns: viewModel.checkIns),
          const SizedBox(height: 14),

          // 3. Behavioral Patterns & Gemini Recommendations
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Padrões Comportamentais',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          insight.isLocalFallback
                              ? 'Análise Preditiva'
                              : 'Gemini IA',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDeep,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Atualizar análise IA',
                        onPressed: viewModel.isSubmitting
                            ? null
                            : viewModel.refreshAiAnalysis,
                        icon: viewModel.isSubmitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.refresh_rounded,
                                size: 20,
                                color: AppTheme.primaryDeep,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...insight.detectedPatterns.map(
                    (pattern) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.primarySoftAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.primaryBorder),
                      ),
                      child: Text(
                        pattern,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  if (insight.recommendations.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Micro-ações sugeridas',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...insight.recommendations.map(
                      (rec) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.primaryBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _iconForCategory(rec.category),
                              size: 20,
                              color: AppTheme.primaryDeep,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rec.title} (${rec.durationMinutes} min)',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    rec.description,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.mutedInk,
                                    ),
                                  ),
                                  if (rec.category ==
                                          RecommendationCategory.breathing ||
                                      rec.category ==
                                          RecommendationCategory.pause ||
                                      rec.category ==
                                          RecommendationCategory.reflection ||
                                      rec.category ==
                                          RecommendationCategory.support) ...[
                                    const SizedBox(height: 4),
                                    TextButton(
                                      onPressed: onOpenSelfCare,
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: const Size(0, 30),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Abrir em Autocuidado →',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForCategory(RecommendationCategory category) {
    switch (category) {
      case RecommendationCategory.breathing:
        return Icons.air_rounded;
      case RecommendationCategory.pause:
        return Icons.accessibility_new_rounded;
      case RecommendationCategory.sleep:
        return Icons.bedtime_rounded;
      case RecommendationCategory.reflection:
        return Icons.edit_note_rounded;
      case RecommendationCategory.support:
        return Icons.volunteer_activism_rounded;
    }
  }
}

class _KpiBox extends StatelessWidget {
  const _KpiBox({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AppTheme.primarySoftAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.primaryBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
