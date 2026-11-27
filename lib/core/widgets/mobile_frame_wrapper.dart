import 'package:material_ui/material_ui.dart';
import '../constants/app_colors.dart';

/// On mobile viewports (<520px), renders full-screen edge-to-edge.
/// On wider web/desktop viewports, centers a sleek mobile-proportioned container
/// so the mobile UX can be previewed cleanly on any screen size.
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
        return ColoredBox(
          color: const Color(0xFF0F172A),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              decoration: BoxDecoration(
                color: AppColors.background,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 36,
                    spreadRadius: 4,
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
