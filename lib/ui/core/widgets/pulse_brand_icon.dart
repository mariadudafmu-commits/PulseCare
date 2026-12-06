import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Rounded square brand icon displaying the PulseCare logo.
class PulseBrandIcon extends StatelessWidget {
  const PulseBrandIcon({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppTheme.primaryBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Padding(
          padding: EdgeInsets.all(size * 0.08),
          child: Image.asset(
            'assets/images/pulsecare_logo.png',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
