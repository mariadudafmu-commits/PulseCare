import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/ai_insight.dart';
import '../../../core/theme/app_theme.dart';
import '../view_models/wellness_view_model.dart';
import '../widgets/cyclic_sigh_card.dart';
import '../widgets/grounding_card.dart';

enum _BreathMode { focus444, calm478 }

class _BreathPhase {
  const _BreathPhase({
    required this.name,
    required this.seconds,
    required this.scale,
  });

  final String name;
  final int seconds;
  final double scale;
}

class CareTab extends StatefulWidget {
  const CareTab({super.key, required this.viewModel});

  final WellnessViewModel viewModel;

  @override
  State<CareTab> createState() => _CareTabState();
}

class _CareTabState extends State<CareTab> {
  static const List<({String title, String desc})> _stretches = [
    (
      title: '1. Alongamento Cervical Suave',
      desc: 'Incline a cabeça lentamente para cada lado por 15s, soltando os ombros.',
    ),
    (
      title: '2. Rotação e Abertura de Ombros',
      desc: 'Gire os ombros para trás em círculos amplos e entrelace os dedos atrás das costas.',
    ),
    (
      title: '3. Alívio de Punhos e Antebraços',
      desc: 'Estenda um braço à frente e puxe suavemente os dedos para trás por 15s cada lado.',
    ),
    (
      title: '4. Expansão Torácica e Respiração',
      desc: 'Eleve os braços acima da cabeça ao inspirar fundo e solte o ar relaxando a coluna.',
    ),
  ];

  // Breathing state
  _BreathMode _breathMode = _BreathMode.focus444;
  bool _breathRunning = false;
  int _breathCycle = 0;
  int _phaseIndex = 0;
  int _phaseSecondsLeft = 0;
  Timer? _breathTimer;

  // 2-minute active break state
  int _stretchSeconds = 120;
  bool _stretchRunning = false;
  bool _stretchCompleted = false;
  Timer? _stretchTimer;

  List<_BreathPhase> get _currentPhases => _breathMode == _BreathMode.focus444
      ? const [
          _BreathPhase(name: 'Inspire', seconds: 4, scale: 1.38),
          _BreathPhase(name: 'Segure', seconds: 4, scale: 1.38),
          _BreathPhase(name: 'Expire', seconds: 4, scale: 0.90),
        ]
      : const [
          _BreathPhase(name: 'Inspire', seconds: 4, scale: 1.38),
          _BreathPhase(name: 'Segure', seconds: 7, scale: 1.38),
          _BreathPhase(name: 'Expire', seconds: 8, scale: 0.90),
        ];

  @override
  void dispose() {
    _breathTimer?.cancel();
    _stretchTimer?.cancel();
    super.dispose();
  }

  void _setBreathMode(_BreathMode mode) {
    if (_breathMode == mode) return;
    final wasRunning = _breathRunning;
    _stopBreathing();
    setState(() => _breathMode = mode);
    if (wasRunning) {
      _startBreathing();
    }
  }

  void _toggleBreathing() {
    if (_breathRunning) {
      _stopBreathing();
    } else {
      _startBreathing();
    }
  }

  void _startBreathing() {
    _breathTimer?.cancel();
    final phases = _currentPhases;
    setState(() {
      _breathRunning = true;
      _breathCycle = 1;
      _phaseIndex = 0;
      _phaseSecondsLeft = phases[0].seconds;
    });

    _breathTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final activePhases = _currentPhases;
      setState(() {
        _phaseSecondsLeft -= 1;
        if (_phaseSecondsLeft <= 0) {
          _phaseIndex = (_phaseIndex + 1) % activePhases.length;
          if (_phaseIndex == 0) {
            _breathCycle += 1;
          }
          _phaseSecondsLeft = activePhases[_phaseIndex].seconds;
        }
      });
    });
  }

  void _stopBreathing() {
    _breathTimer?.cancel();
    _breathTimer = null;
    if (!mounted) return;
    setState(() {
      _breathRunning = false;
      _phaseIndex = 0;
      _phaseSecondsLeft = 0;
    });
  }

  void _toggleStretchTimer() {
    if (_stretchRunning) {
      _stretchTimer?.cancel();
      _stretchTimer = null;
      setState(() => _stretchRunning = false);
      return;
    }

    if (_stretchSeconds <= 0) {
      _stretchSeconds = 120;
    }

    setState(() {
      _stretchRunning = true;
      _stretchCompleted = false;
    });

    _stretchTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _stretchSeconds -= 1;
        if (_stretchSeconds <= 0) {
          _stretchSeconds = 0;
          _stretchRunning = false;
          _stretchCompleted = true;
          _stretchTimer?.cancel();
          _stretchTimer = null;
        }
      });
    });
  }

  void _resetStretchTimer() {
    _stretchTimer?.cancel();
    _stretchTimer = null;
    setState(() {
      _stretchRunning = false;
      _stretchCompleted = false;
      _stretchSeconds = 120;
    });
  }

  Future<void> _callCvv() async {
    final uri = Uri(scheme: 'tel', path: '188');
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível abrir o discador. Ligue gratuitamente para 188 (CVV).',
          ),
        ),
      );
    }
  }

  String _dailyRecommendationText(int riskScore, AiInsight? insight) {
    final latest = widget.viewModel.checkIns.isNotEmpty
        ? widget.viewModel.checkIns.first
        : null;
    if (insight != null &&
        !insight.isLocalFallback &&
        insight.recommendations.isNotEmpty) {
      final top = insight.recommendations.first;
      return 'Sugestão do Gemini para hoje: ${top.title} (${top.durationMinutes} min) — ${top.description}';
    }
    if (riskScore >= 65) {
      return 'Seu índice preventivo está em Alerta de Exaustão ($riskScore%). Hoje, priorize a Respiração Calma 4-7-8 por 3 ciclos antes de dormir e evite telas 30 minutos antes de deitar.';
    }
    if (latest != null && latest.anxietyLevel >= 7) {
      return 'Sua ansiedade está elevada hoje (${latest.anxietyLevel}/10). Comece pelo Suspiro Cíclico (2 min) e, se a mente continuar acelerada, faça a Ancoragem 5-4-3-2-1 logo abaixo.';
    }
    if (riskScore >= 42) {
      return 'Seu índice está em Atenção Moderada ($riskScore%). Faça uma Pausa Ativa de 2 Minutos entre blocos de estudo e trabalho para aliviar a tensão muscular.';
    }
    return 'Seu ritmo está Equilibrado ($riskScore%)! Use 1 minuto da Respiração Foco 4-4-4 antes de iniciar suas tarefas principais para manter a clareza mental.';
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.viewModel.summary;
    final insight = widget.viewModel.latestInsight;
    final latest = widget.viewModel.checkIns.isNotEmpty
        ? widget.viewModel.checkIns.first
        : null;
    final anxietyFocus =
        latest != null &&
        (latest.anxietyLevel >= 7 ||
            (latest.anxietyLevel >= 5 &&
                latest.tags.any(
                  (t) => t.contains('Reunião') || t.contains('Provas'),
                )));
    final riskScore = (insight != null && !insight.isLocalFallback)
        ? insight.riskScore
        : summary.riskScore;
    final isHighRisk =
        riskScore >= 65 || (insight?.seekProfessionalHelp ?? false);

    final activePhase = _breathRunning ? _currentPhases[_phaseIndex] : null;
    final orbScale = activePhase?.scale ?? 1.0;

    final elapsed = 120 - _stretchSeconds;
    final stepIdx = (elapsed ~/ 30).clamp(0, _stretches.length - 1);
    final mins = (_stretchSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_stretchSeconds % 60).toString().padLeft(2, '0');

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Personalized Recommendation Highlight Card (Soft Lavender Gradient)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF3ECFF), Color(0xFFE9DDFF)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.primaryBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Recomendação Personalizada',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDeep,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Hoje',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _dailyRecommendationText(riskScore, insight),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.48,
                    color: AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Cyclic Sighing Card
          CyclicSighCard(highlighted: anxietyFocus),
          const SizedBox(height: 14),

          // 3. 5-4-3-2-1 Sensory Grounding Card
          GroundingCard(highlighted: anxietyFocus),
          const SizedBox(height: 14),

          // 4. Guided Breathing Card (4-4-4 & 4-7-8)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Respiração Guiada',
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
                          color: AppTheme.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Ciclo $_breathCycle',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeToggleButton(
                          label: 'Foco 4-4-4',
                          selected: _breathMode == _BreathMode.focus444,
                          onTap: () => _setBreathMode(_BreathMode.focus444),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeToggleButton(
                          label: 'Calma 4-7-8',
                          selected: _breathMode == _BreathMode.calm478,
                          onTap: () => _setBreathMode(_BreathMode.calm478),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: SizedBox(
                      width: 164,
                      height: 164,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 154,
                            height: 154,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.primaryBorder,
                                width: 2,
                              ),
                            ),
                          ),
                          AnimatedScale(
                            scale: orbScale,
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeInOut,
                            child: Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const RadialGradient(
                                  center: Alignment(-0.3, -0.3),
                                  colors: [Color(0xFFCBB6FF), AppTheme.primary],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    activePhase?.name ?? 'Pronto',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _breathRunning
                                        ? '${_phaseSecondsLeft}s'
                                        : '--',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _toggleBreathing,
                    child: Text(
                      _breathRunning
                          ? 'Pausar Respiração'
                          : 'Iniciar Respiração',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. 2-Minute Active Break Timer
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pausa Ativa de 2 Minutos',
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
                          color: AppTheme.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Etapa ${stepIdx + 1}/4',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoftAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.primaryBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _stretchCompleted
                              ? 'Pausa Ativa Concluída!'
                              : _stretches[stepIdx].title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _stretchCompleted
                              ? 'Excelente! Seu corpo e foco agradeceram esses 2 minutos.'
                              : _stretches[stepIdx].desc,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$mins:$secs',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryDeep,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _toggleStretchTimer,
                          child: Text(
                            _stretchRunning
                                ? 'Pausar'
                                : _stretchCompleted
                                ? 'Concluído! Repetir'
                                : _stretchSeconds < 120
                                ? 'Continuar Pausa'
                                : 'Iniciar Pausa',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _resetStretchTimer,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('Zerar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Preventive Professional Support + CVV 188
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isHighRisk ? const Color(0xFFFEF2F2) : AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isHighRisk
                    ? const Color(0xFFFCA5A5)
                    : AppTheme.primaryBorder,
                width: 1.4,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Apoio Profissional Preventivo',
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
                        color: isHighRisk
                            ? AppTheme.highRiskBg
                            : AppTheme.primarySoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isHighRisk ? 'Prioritário Hoje' : 'Rede de Apoio',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isHighRisk
                              ? AppTheme.highRiskFg
                              : AppTheme.primaryDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Cuidar da saúde mental antes da crise é um sinal de inteligência emocional. Caso note cansaço persistente por mais de duas semanas, considere conversar com o núcleo psicopedagógico da sua faculdade ou um psicólogo.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AppTheme.mutedInk,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _callCvv,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF281845),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                  label: const Text('Ligar 188 — CVV (Apoio Emocional 24h)'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeToggleButton extends StatelessWidget {
  const _ModeToggleButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primarySoft : AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.primaryBorder,
            width: selected ? 1.6 : 1.1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppTheme.primaryDeep : AppTheme.mutedInk,
          ),
        ),
      ),
    );
  }
}
