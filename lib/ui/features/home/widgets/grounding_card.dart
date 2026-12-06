import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

class _GroundingStep {
  const _GroundingStep({
    required this.count,
    required this.title,
    required this.icon,
    required this.hint,
  });

  final int count;
  final String title;
  final IconData icon;
  final String hint;
}

/// Interactive 5-4-3-2-1 sensory grounding exercise.
class GroundingCard extends StatefulWidget {
  const GroundingCard({super.key, this.highlighted = false});

  final bool highlighted;

  @override
  State<GroundingCard> createState() => _GroundingCardState();
}

class _GroundingCardState extends State<GroundingCard> {
  static const List<_GroundingStep> _steps = [
    _GroundingStep(
      count: 5,
      title: 'coisas que você vê',
      icon: Icons.visibility_outlined,
      hint: 'Olhe ao redor: cores, luzes, objetos, detalhes.',
    ),
    _GroundingStep(
      count: 4,
      title: 'coisas que você pode tocar',
      icon: Icons.back_hand_outlined,
      hint: 'Pés no chão, tecido da roupa, a mesa, o celular.',
    ),
    _GroundingStep(
      count: 3,
      title: 'sons que você ouve',
      icon: Icons.hearing_rounded,
      hint: 'Ruídos distantes, ventilação, sua própria respiração.',
    ),
    _GroundingStep(
      count: 2,
      title: 'cheiros que você sente',
      icon: Icons.air_rounded,
      hint: 'Se não sentir nenhum, respire fundo e note o ar.',
    ),
    _GroundingStep(
      count: 1,
      title: 'sabor ou sensação na boca',
      icon: Icons.water_drop_outlined,
      hint: 'Um gole de água, o gosto do café ou só a língua relaxada.',
    ),
  ];

  int _stepIndex = 0;
  late List<bool> _marked = List<bool>.filled(_steps[0].count, false);
  bool _finished = false;
  String? _feeling;

  bool get _stepDone => _marked.every((m) => m);

  void _toggleItem(int index) {
    HapticFeedback.selectionClick();
    setState(() => _marked[index] = !_marked[index]);
  }

  void _next() {
    if (_stepIndex >= _steps.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _stepIndex += 1;
      _marked = List<bool>.filled(_steps[_stepIndex].count, false);
    });
  }

  void _restart() {
    setState(() {
      _stepIndex = 0;
      _marked = List<bool>.filled(_steps[0].count, false);
      _finished = false;
      _feeling = null;
    });
  }

  String? get _feelingResponse {
    switch (_feeling) {
      case 'Mais presente':
        return 'Ótimo! Leve essa calma para o seu próximo compromisso.';
      case 'Igual':
        return 'Tudo bem. Repetir mais uma vez costuma ajudar.';
      case 'Ainda agitado':
        return 'Experimente agora o Suspiro Cíclico logo acima para acalmar o corpo.';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Ancoragem 5-4-3-2-1',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: widget.highlighted
                        ? AppTheme.moderateRiskBg
                        : AppTheme.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    widget.highlighted ? 'Recomendado agora' : '2–3 min',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: widget.highlighted
                          ? AppTheme.moderateRiskFg
                          : AppTheme.primaryDeep,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Traga a mente para o presente usando os 5 sentidos.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.mutedInk,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: List.generate(_steps.length, (i) {
                final filled = _finished || i <= _stepIndex;
                return Expanded(
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(right: i < _steps.length - 1 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: filled ? AppTheme.primary : AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            if (_finished) ..._buildFinished() else ..._buildStep(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStep() {
    final step = _steps[_stepIndex];
    final isLast = _stepIndex == _steps.length - 1;
    final canSkip = _stepIndex == 3;

    return [
      Row(
        children: [
          Icon(step.icon, size: 22, color: AppTheme.primaryDeep),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Encontre ${step.count} ${step.title}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        step.hint,
        style: const TextStyle(
          fontSize: 12.5,
          height: 1.4,
          color: AppTheme.mutedInk,
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: List.generate(step.count, (i) {
          final marked = _marked[i];
          return Semantics(
            container: true,
            button: true,
            selected: marked,
            label: 'Marcar item ${i + 1}',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _toggleItem(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: marked ? AppTheme.primary : AppTheme.primarySoftAlt,
                  border: Border.all(
                    color: marked ? AppTheme.primary : AppTheme.primaryBorder,
                    width: 1.4,
                  ),
                ),
                child: marked
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : null,
              ),
            ),
          );
        }),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _stepDone ? _next : null,
        child: Text(isLast ? 'Concluir' : 'Próximo'),
      ),
      if (canSkip)
        TextButton(onPressed: _next, child: const Text('Pular esta etapa')),
    ];
  }

  List<Widget> _buildFinished() {
    const feelings = ['Mais presente', 'Igual', 'Ainda agitado'];
    final response = _feelingResponse;

    return [
      const Text(
        'Muito bem! Como você se sente agora?',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppTheme.ink,
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: feelings.map((label) {
          final selected = _feeling == label;
          return Semantics(
            button: true,
            selected: selected,
            label: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _feeling = label),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFE0CEFF)
                      : AppTheme.primarySoftAlt,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected ? AppTheme.primary : AppTheme.primaryBorder,
                    width: selected ? 1.5 : 1.1,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppTheme.primaryDeep : AppTheme.mutedInk,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
      if (response != null) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.primarySoftAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primaryBorder),
          ),
          child: Text(
            response,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: _restart,
        child: const Text('Recomeçar ancoragem'),
      ),
    ];
  }
}
