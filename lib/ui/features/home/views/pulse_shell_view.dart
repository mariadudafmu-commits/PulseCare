import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/ai_insight.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pulse_brand_icon.dart';
import '../view_models/wellness_view_model.dart';
import 'care_tab.dart';
import 'check_in_tab.dart';
import 'history_tab.dart';
import 'insights_tab.dart';

class PulseShellView extends StatefulWidget {
  const PulseShellView({super.key, required this.viewModel, this.onSignOut});

  final WellnessViewModel viewModel;
  final Future<void> Function()? onSignOut;

  @override
  State<PulseShellView> createState() => _PulseShellViewState();
}

class _PulseShellViewState extends State<PulseShellView> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.viewModel.loadInitialData();
  }

  @override
  void didUpdateWidget(covariant PulseShellView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      widget.viewModel.loadInitialData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final insight = vm.latestInsight;
        final riskLevel = (insight != null && !insight.isLocalFallback)
            ? RiskLevel.fromScore(insight.riskScore)
            : vm.summary.riskLevel;

        final pages = [
          CheckInTab(viewModel: vm),
          InsightsTab(
            viewModel: vm,
            onOpenSelfCare: () => setState(() => _selectedIndex = 2),
          ),
          CareTab(viewModel: vm),
          HistoryTab(viewModel: vm),
        ];

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                // Sticky Brand Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFAF7FF),
                    border: Border(
                      bottom: BorderSide(color: AppTheme.primaryBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      const PulseBrandIcon(size: 38),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'PulseCare',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                                height: 1.1,
                              ),
                            ),
                            SizedBox(height: 2),
                            _MarqueeText(
                              text: 'Pequenos check-ins diários pensados em você',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.riskBg(riskLevel),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: AppTheme.riskFg(riskLevel),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                riskLevel.labelPt,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.riskFg(riskLevel),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.onSignOut != null) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Sair da conta',
                          onPressed: widget.onSignOut,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 20,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Demo Status Bar (shown only in local prototype mode)
                if (!vm.isCloudConnected)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    decoration: const BoxDecoration(
                      color: AppTheme.primarySoftAlt,
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFE6DAFF)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            vm.isGeminiEnabled
                                ? 'Modo Local + Gemini IA'
                                : 'Modo Protótipo (7 dias base)',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.mutedInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _MiniBarButton(
                          label: 'Simular Exaustão',
                          isDanger: true,
                          onTap: vm.isLoading ? null : vm.simulateBurnout,
                        ),
                        const SizedBox(width: 6),
                        _MiniBarButton(
                          label: 'Restaurar',
                          onTap: vm.isLoading ? null : vm.restoreDemoBaseline,
                        ),
                      ],
                    ),
                  ),

                // Active Tab Body
                Expanded(
                  child: IndexedStack(index: _selectedIndex, children: pages),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.fact_check_outlined),
                selectedIcon: Icon(Icons.fact_check_rounded),
                label: 'Check-in',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart_rounded),
                label: 'Análise IA',
              ),
              NavigationDestination(
                icon: Icon(Icons.favorite_border_rounded),
                selectedIcon: Icon(Icons.favorite_rounded),
                label: 'Autocuidado',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history_rounded),
                label: 'Histórico',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniBarButton extends StatelessWidget {
  const _MiniBarButton({
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isDanger ? const Color(0xFFFEF2F2) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDanger ? const Color(0xFFFECACA) : AppTheme.primaryBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isDanger ? const Color(0xFFB91C1C) : AppTheme.ink,
          ),
        ),
      ),
    );
  }
}

class _MarqueeText extends StatefulWidget {
  const _MarqueeText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<_MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<_MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _startDelayTimer;

  static const double _gap = 42.0;
  static const double _pixelsPerSecond = 32.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _startDelayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _ensureScrolling(double totalDistance) {
    final isWidgetTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (isWidgetTest) return;

    final targetMs = (totalDistance / _pixelsPerSecond * 1000).round();
    if (_controller.duration?.inMilliseconds == targetMs &&
        (_controller.isAnimating || _startDelayTimer?.isActive == true)) {
      return;
    }

    _controller.duration = Duration(milliseconds: targetMs);
    if (!_controller.isAnimating && _startDelayTimer == null) {
      _startDelayTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) {
          _controller.repeat();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: TextDirection.ltr,
        )..layout();

        final textWidth = painter.width;
        final availableWidth = constraints.maxWidth;

        if (textWidth <= availableWidth || !availableWidth.isFinite) {
          return Text(widget.text, maxLines: 1, style: widget.style);
        }

        final totalDistance = textWidth + _gap;
        _ensureScrolling(totalDistance);

        return ClipRect(
          child: SizedBox(
            width: availableWidth,
            height: painter.height,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final dx = -_controller.value * totalDistance;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: child,
                );
              },
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                maxWidth: double.infinity,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.text, maxLines: 1, style: widget.style),
                    const SizedBox(width: _gap),
                    Text(widget.text, maxLines: 1, style: widget.style),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
