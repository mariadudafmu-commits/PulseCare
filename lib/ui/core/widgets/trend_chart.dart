import 'package:material_ui/material_ui.dart';

import '../../../domain/models/check_in.dart';
import '../theme/app_theme.dart';

/// Interactive 7-day line chart comparing Stress (1–10) vs. Sleep (hours).
class TrendChart extends StatefulWidget {
  const TrendChart({super.key, required this.checkIns});

  final List<CheckIn> checkIns;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant TrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checkIns != widget.checkIns) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chronological = widget.checkIns.take(7).toList().reversed.toList();
    final selectedEntry =
        _selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < chronological.length
        ? chronological[_selectedIndex!]
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Evolução: Estresse, Ansiedade e Sono',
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
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Últimos 7 registros',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryDeep,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (chronological.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'Faça seu primeiro check-in para visualizar a evolução.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.mutedInk, fontSize: 13),
                  ),
                ),
              )
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  const height = 172.0;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => _selectNearestPoint(
                      details.localPosition.dx,
                      width,
                      chronological.length,
                    ),
                    child: SizedBox(
                      height: height,
                      width: width,
                      child: CustomPaint(
                        painter: _StressSleepChartPainter(
                          entries: chronological,
                          selectedIndex: _selectedIndex,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              const Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _LegendDot(
                      color: AppTheme.stressSeries,
                      label: 'Estresse (1-10)',
                    ),
                    _LegendDot(
                      color: AppTheme.anxietySeries,
                      label: 'Ansiedade (1-10)',
                    ),
                    _LegendDot(
                      color: AppTheme.sleepSeries,
                      label: 'Sono (horas)',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoftAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.primaryBorder),
                ),
                child: Text(
                  selectedEntry == null
                      ? 'Toque em um ponto do gráfico para ver detalhes do dia.'
                      : '${selectedEntry.formattedDate} — Humor: ${selectedEntry.moodEmoji} ${selectedEntry.moodLabel} | ${selectedEntry.sleepLogged ? 'Sono: ${selectedEntry.sleepHours.toStringAsFixed(1)}h' : 'Sono já registrado no dia'} | Estresse: ${selectedEntry.stressLevel}/10 | Ansiedade: ${selectedEntry.anxietyLevel}/10',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _selectNearestPoint(double tapX, double totalWidth, int count) {
    if (count == 0) return;
    if (count == 1) {
      setState(() => _selectedIndex = 0);
      return;
    }

    const padL = 26.0;
    const padR = 14.0;
    final plotW = totalWidth - padL - padR;
    if (plotW <= 0) return;

    final ratio = ((tapX - padL) / plotW).clamp(0.0, 1.0);
    final idx = (ratio * (count - 1)).round().clamp(0, count - 1);
    setState(() => _selectedIndex = idx);
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.mutedInk,
          ),
        ),
      ],
    );
  }
}

class _StressSleepChartPainter extends CustomPainter {
  _StressSleepChartPainter({
    required this.entries,
    required this.selectedIndex,
  });

  final List<CheckIn> entries;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 26.0;
    const padR = 14.0;
    const padT = 14.0;
    const padB = 26.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    if (plotW <= 0 || plotH <= 0) return;

    final gridPaint = Paint()
      ..color = const Color(0xFFEDE4FF)
      ..strokeWidth = 1;

    for (var v = 0; v <= 12; v += 3) {
      final y = padT + plotH - (v / 12) * plotH;
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '$v',
          style: const TextStyle(fontSize: 9.5, color: AppTheme.mutedInk),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    final count = entries.length;
    final sleepPoints = <Offset>[];
    final stressPoints = <Offset>[];
    final anxietyPoints = <Offset>[];

    for (var i = 0; i < count; i++) {
      final entry = entries[i];
      final x = count == 1
          ? padL + plotW / 2
          : padL + (i / (count - 1)) * plotW;
      final ySleep =
          padT + plotH - (entry.sleepHours.clamp(0, 12) / 12) * plotH;
      final yStress =
          padT + plotH - (entry.stressLevel.clamp(0, 12) / 12) * plotH;
      final yAnxiety =
          padT + plotH - (entry.anxietyLevel.clamp(0, 12) / 12) * plotH;

      sleepPoints.add(Offset(x, ySleep));
      stressPoints.add(Offset(x, yStress));
      anxietyPoints.add(Offset(x, yAnxiety));

      if (selectedIndex == i) {
        final highlightPaint = Paint()
          ..color = AppTheme.primary.withValues(alpha: 0.25)
          ..strokeWidth = 2;
        canvas.drawLine(
          Offset(x, padT),
          Offset(x, padT + plotH),
          highlightPaint,
        );
      }

      final datePainter = TextPainter(
        text: TextSpan(
          text: entry.formattedDate,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: selectedIndex == i ? FontWeight.w700 : FontWeight.w500,
            color: selectedIndex == i
                ? AppTheme.primaryDeep
                : AppTheme.mutedInk,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      datePainter.paint(
        canvas,
        Offset(x - datePainter.width / 2, size.height - 18),
      );
    }

    _drawLine(canvas, sleepPoints, AppTheme.sleepSeries);
    _drawLine(canvas, anxietyPoints, AppTheme.anxietySeries);
    _drawLine(canvas, stressPoints, AppTheme.stressSeries);

    for (var i = 0; i < count; i++) {
      final isSelected = selectedIndex == i;
      final radius = isSelected ? 6.0 : 4.5;
      _drawDot(canvas, sleepPoints[i], AppTheme.sleepSeries, radius);
      _drawDot(canvas, anxietyPoints[i], AppTheme.anxietySeries, radius);
      _drawDot(canvas, stressPoints[i], AppTheme.stressSeries, radius);
    }
  }

  void _drawLine(Canvas canvas, List<Offset> points, Color color) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, paint);
  }

  void _drawDot(Canvas canvas, Offset center, Color color, double radius) {
    canvas.drawCircle(center, radius + 1.5, Paint()..color = Colors.white);
    canvas.drawCircle(center, radius, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _StressSleepChartPainter oldDelegate) =>
      oldDelegate.entries != entries ||
      oldDelegate.selectedIndex != selectedIndex;
}
