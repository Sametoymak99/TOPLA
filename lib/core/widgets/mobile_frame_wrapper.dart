import 'package:material_ui/material_ui.dart';
import '../constants/app_colors.dart';

/// On mobile viewports (<=520px), renders full-screen edge-to-edge.
/// On wider desktop viewports, renders inside the signature phone bezel
/// with Dynamic Island & status bar on a warm stone (#E7E5DF) backdrop.
class MobileFrameWrapper extends StatelessWidget {
  const MobileFrameWrapper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 520) {
          return child;
        }
        final frameHeight = (constraints.maxHeight - 40).clamp(560.0, 870.0);
        return ColoredBox(
          color: const Color(0xFFE7E5DF),
          child: Center(
            child: Container(
              width: 424,
              height: frameHeight,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(48),
                border: Border.all(
                  color: const Color(0xFF0E1116),
                  width: 11,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0E1116).withValues(alpha: 0.48),
                    blurRadius: 72,
                    offset: const Offset(0, 32),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    height: 36,
                    color: AppColors.surface,
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '9:41',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0E1116),
                            decoration: TextDecoration.none,
                          ),
                        ),
                        Container(
                          width: 96,
                          height: 22,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        const Row(
                          children: [
                            Icon(
                              Icons.signal_cellular_alt_rounded,
                              size: 14,
                              color: Color(0xFF0E1116),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.wifi_rounded,
                              size: 14,
                              color: Color(0xFF0E1116),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.battery_full_rounded,
                              size: 15,
                              color: Color(0xFF0E1116),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
