import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

class _SighPhase {
  const _SighPhase({
    required this.name,
    required this.seconds,
    required this.scale,
  });

  final String name;
  final int seconds;
  final double scale;
}

/// Interactive "Suspiro Cíclico" (cyclic sighing) guided exercise.
class CyclicSighCard extends StatefulWidget {
  const CyclicSighCard({super.key, this.highlighted = false});

  final bool highlighted;

  @override
  State<CyclicSighCard> createState() => _CyclicSighCardState();
}

class _CyclicSighCardState extends State<CyclicSighCard> {
  static const List<_SighPhase> _phases = [
    _SighPhase(name: 'Inspire pelo nariz', seconds: 3, scale: 1.25),
    _SighPhase(name: 'Mais um pouco', seconds: 1, scale: 1.42),
    _SighPhase(name: 'Solte devagar pela boca', seconds: 6, scale: 0.90),
  ];

  static const int _cycleSeconds = 10;

  int _totalCycles = 12;
  bool _running = false;
  bool _completed = false;
  bool _vibrate = true;
  int _cycle = 0;
  int _phaseIndex = 0;
  int _phaseSecondsLeft = 0;
  int _elapsedSeconds = 0;
  Timer? _timer;

  int get _totalSeconds => _totalCycles * _cycleSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _vibratePhase(int phaseIndex) {
    if (!_vibrate) return;
    if (phaseIndex == 1) {
      HapticFeedback.mediumImpact();
      Future<void>.delayed(
        const Duration(milliseconds: 180),
        HapticFeedback.mediumImpact,
      );
    } else {
      HapticFeedback.lightImpact();
    }
  }

  void _setDuration(int cycles) {
    if (_totalCycles == cycles) return;
    _timer?.cancel();
    _timer = null;
    setState(() {
      _totalCycles = cycles;
      _running = false;
      _completed = false;
      _cycle = 0;
      _phaseIndex = 0;
      _phaseSecondsLeft = 0;
      _elapsedSeconds = 0;
    });
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      _timer = null;
      setState(() => _running = false);
      return;
    }

    final isFresh = _cycle == 0 || _completed;
    setState(() {
      _running = true;
      _completed = false;
      if (isFresh) {
        _cycle = 1;
        _phaseIndex = 0;
        _phaseSecondsLeft = _phases[0].seconds;
        _elapsedSeconds = 0;
      }
    });
    if (isFresh) _vibratePhase(0);

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      var vibrateIndex = -1;
      setState(() {
        _elapsedSeconds += 1;
        _phaseSecondsLeft -= 1;
        if (_phaseSecondsLeft <= 0) {
          final nextPhase = _phaseIndex + 1;
          if (nextPhase >= _phases.length) {
            if (_cycle >= _totalCycles) {
              _timer?.cancel();
              _timer = null;
              _running = false;
              _completed = true;
              _phaseIndex = 0;
              _phaseSecondsLeft = 0;
              return;
            }
            _cycle += 1;
            _phaseIndex = 0;
          } else {
            _phaseIndex = nextPhase;
          }
          _phaseSecondsLeft = _phases[_phaseIndex].seconds;
          vibrateIndex = _phaseIndex;
        }
      });
      if (vibrateIndex >= 0) _vibratePhase(vibrateIndex);
    });
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _running = false;
      _completed = false;
      _cycle = 0;
      _phaseIndex = 0;
      _phaseSecondsLeft = 0;
      _elapsedSeconds = 0;
    });
  }

  String get _remainingLabel {
    final remaining = (_totalSeconds - _elapsedSeconds).clamp(0, _totalSeconds);
    final minutes = remaining ~/ 60;
    final seconds = (remaining % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final active = _running || (_cycle > 0 && !_completed);
    final phase = active ? _phases[_phaseIndex] : null;
    final orbScale = _running ? (phase?.scale ?? 1.0) : 1.0;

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
                    'Suspiro Cíclico',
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
                    widget.highlighted ? 'Recomendado agora' : 'Reset rápido',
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
              'Duas inspirações pelo nariz e uma expiração longa pela boca. Acalma o corpo em poucos minutos.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.mutedInk,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SighToggleButton(
                    label: '2 min',
                    selected: _totalCycles == 12,
                    onTap: () => _setDuration(12),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SighToggleButton(
                    label: '5 min',
                    selected: _totalCycles == 30,
                    onTap: () => _setDuration(30),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
                              color: AppTheme.primary.withValues(alpha: 0.35),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            phase?.name ?? 'Pronto',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            active ? '${_phaseSecondsLeft}s' : '--',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Ciclo $_cycle/$_totalCycles • $_remainingLabel restantes',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedInk,
                ),
              ),
            ),
            if (_completed) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoftAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primaryBorder),
                ),
                child: const Text(
                  'Concluído! Se o coração ainda estiver acelerado, beba um gole de água gelada ou lave o rosto com água fria.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Vibrar a cada fase',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.mutedInk),
                  ),
                ),
                Switch(
                  value: _vibrate,
                  onChanged: (value) => setState(() => _vibrate = value),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _toggle,
                    child: Text(
                      _running
                          ? 'Pausar Suspiro'
                          : _completed
                          ? 'Repetir Suspiro'
                          : 'Iniciar Suspiro',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Reiniciar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SighToggleButton extends StatelessWidget {
  const _SighToggleButton({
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
