import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/check_in.dart';
import '../../../core/theme/app_theme.dart';
import '../view_models/wellness_view_model.dart';

class CheckInTab extends StatefulWidget {
  const CheckInTab({super.key, required this.viewModel});

  final WellnessViewModel viewModel;

  @override
  State<CheckInTab> createState() => _CheckInTabState();
}

class _CheckInTabState extends State<CheckInTab> {
  static const List<({int value, String emoji, String label})> _moodOptions = [
    (value: 1, emoji: '😫', label: 'Esgotado'),
    (value: 2, emoji: '😕', label: 'Cansado'),
    (value: 3, emoji: '😐', label: 'Neutro'),
    (value: 4, emoji: '🙂', label: 'Bem'),
    (value: 5, emoji: '😄', label: 'Ótimo'),
  ];

  static const List<String> _contextTags = [
    'Faculdade / TCC',
    'Trabalho',
    'Reunião / Apresentação',
    'Provas / Prazos',
    'Exercício',
    'Pausa / Lazer',
  ];

  int _selectedMood = 3;
  double _sleepHours = 7.0;
  SleepQuality _sleepQuality = SleepQuality.good;
  int _anxietyLevel = 4;
  int _stressLevel = 5;
  final Set<String> _selectedTags = {'Faculdade / TCC'};
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveCheckIn() async {
    final ok = await widget.viewModel.submitCheckIn(
      mood: _selectedMood,
      sleepHours: _sleepHours,
      sleepQuality: _sleepQuality,
      stressLevel: _stressLevel,
      anxietyLevel: _anxietyLevel,
      note: _noteController.text,
      tags: _selectedTags.toList(),
    );

    if (!mounted) return;
    if (ok) {
      _noteController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Check-in registrado!'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final showSleepCard = !vm.hasLoggedSleepToday;
    final allowedSleepQualities = SleepQuality.allowedForHours(_sleepHours);
    final sleepHint = SleepQuality.restrictionHintForHours(_sleepHours);

    var step = 1;
    final moodStep = step++;
    final sleepStep = showSleepCard ? step++ : null;
    final anxietyStep = step++;
    final stressStep = step++;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Mood Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardHeaderRow(
                    title: '$moodStep. Como você está agora?',
                    badge: '< 2 min',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: _moodOptions.map((option) {
                      final selected = _selectedMood == option.value;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: option.value < 5 ? 6 : 0,
                          ),
                          child: Semantics(
                            button: true,
                            selected: selected,
                            label: 'Humor ${option.label}',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  setState(() => _selectedMood = option.value),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.primarySoft
                                      : AppTheme.primarySoftAlt,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? AppTheme.primary
                                        : AppTheme.primaryBorder,
                                    width: selected ? 1.8 : 1.1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      option.emoji,
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        option.label,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? AppTheme.primaryDeep
                                              : AppTheme.mutedInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Sleep Card (hidden if already logged earlier today)
          if (showSleepCard) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CardHeaderRow(
                      title: '$sleepStep. Sono na última noite',
                      badge: 'Qualidade: ${_sleepQuality.label}',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Duração estimada',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.mutedInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_sleepHours.toStringAsFixed(1)}h',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryDeep,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _sleepHours,
                      min: 3.0,
                      max: 12.0,
                      divisions: 18,
                      label: '${_sleepHours.toStringAsFixed(1)}h',
                      onChanged: (value) => setState(() {
                        _sleepHours = value;
                        _sleepQuality = SleepQuality.clampForHours(
                          _sleepQuality,
                          value,
                        );
                      }),
                    ),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: SleepQuality.values.map((quality) {
                        final allowed = allowedSleepQualities.contains(quality);
                        final active = _sleepQuality == quality;
                        return _SelectablePill(
                          label: quality.label,
                          active: active,
                          enabled: allowed,
                          onTap: allowed
                              ? () => setState(() => _sleepQuality = quality)
                              : null,
                        );
                      }).toList(),
                    ),
                    if (sleepHint != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        sleepHint,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Anxiety Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardHeaderRow(
                    title: '$anxietyStep. Nível de ansiedade',
                    badge: AppTheme.anxietyBadgeLabel(_anxietyLevel),
                    badgeBg: AppTheme.anxietyBadgeBg(_anxietyLevel),
                    badgeFg: AppTheme.anxietyBadgeFg(_anxietyLevel),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Inquietação ou mente acelerada (1 a 10)',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_anxietyLevel / 10',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDeep,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _anxietyLevel.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '$_anxietyLevel / 10',
                    onChanged: (value) =>
                        setState(() => _anxietyLevel = value.round()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Stress & Routine Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardHeaderRow(
                    title: '$stressStep. Nível de estresse e rotina',
                    badge: AppTheme.stressBadgeLabel(_stressLevel),
                    badgeBg: AppTheme.stressBadgeBg(_stressLevel),
                    badgeFg: AppTheme.stressBadgeFg(_stressLevel),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pressão percebida (1 a 10)',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_stressLevel / 10',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDeep,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _stressLevel.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '$_stressLevel / 10',
                    onChanged: (value) =>
                        setState(() => _stressLevel = value.round()),
                  ),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: _contextTags.map((tag) {
                      final active = _selectedTags.contains(tag);
                      return _SelectablePill(
                        label: tag,
                        active: active,
                        onTap: () {
                          setState(() {
                            if (active) {
                              _selectedTags.remove(tag);
                            } else {
                              _selectedTags.add(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteController,
                    maxLength: 240,
                    decoration: const InputDecoration(
                      hintText:
                          'Alguma observação rápida sobre hoje? (opcional)',
                      counterText: '',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (vm.errorMessage != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.highRiskBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                vm.errorMessage!,
                style: const TextStyle(
                  color: AppTheme.highRiskFg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          // Primary Gradient CTA
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FilledButton(
              onPressed: vm.isSubmitting ? null : _saveCheckIn,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                minimumSize: const Size.fromHeight(52),
              ),
              child: vm.isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      vm.isGeminiEnabled
                          ? 'Registrar Check-in e Analisar (Gemini)'
                          : 'Registrar Check-in Diário',
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardHeaderRow extends StatelessWidget {
  const _CardHeaderRow({
    required this.title,
    required this.badge,
    this.badgeBg = AppTheme.primarySoft,
    this.badgeFg = AppTheme.primaryDeep,
  });

  final String title;
  final String badge;
  final Color badgeBg;
  final Color badgeFg;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            badge,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeFg,
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectablePill extends StatelessWidget {
  const _SelectablePill({
    required this.label,
    required this.active,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.38,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: active ? const Color(0xFFE0CEFF) : AppTheme.primarySoftAlt,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active ? AppTheme.primary : AppTheme.primaryBorder,
                width: active ? 1.5 : 1.1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active ? AppTheme.primaryDeep : AppTheme.mutedInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
