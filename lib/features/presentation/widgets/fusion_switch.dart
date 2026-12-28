import 'package:material_ui/material_ui.dart';

import '../../../core/theme/fusion_motion.dart';
import '../../../core/theme/fusion_tokens_scope.dart';

/// Fusion switch (component.switch + semantic.switch tokens):
/// 48x28 pill track, 24 knob, blue when on.
///
/// The component.switch dimensions are raw tokens (hardcoded
/// per suite practice); the switch colors come from the semantic
/// tokens via FusionTokens. Same recipe as quiet-day.
///
/// The tap area is 48x44: the suite rule forbids targets under
/// 44 dp, so the switch pads vertically without changing size.
class FusionSwitch extends StatelessWidget {
  const FusionSwitch({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final tokens = FusionTokensScope.of(context);

    final bool isDark = theme.brightness == Brightness.dark;
    final String prefix = isDark ? 'semantic.dark' : 'semantic.light';

    const double width = 48; // component.switch.width
    const double height = 28; // component.switch.height
    const double knobSize = height - 4;

    final Color track = value
        ? theme.colorScheme.primary
        : tokens.color('$prefix.switch.offTrack');
    final Color knob = value
        ? tokens.color('$prefix.switch.onKnob')
        : tokens.color('$prefix.switch.offKnob');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: AnimatedContainer(
          duration: FusionMotion.fast,
          width: width,
          height: height,
          padding: const EdgeInsets.all(2),
          // component.switch.radius 999 (pill).
          decoration: BoxDecoration(
            color: track,
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedAlign(
            duration: FusionMotion.fast,
            curve: FusionMotion.curve,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: FusionMotion.fast,
              width: knobSize,
              height: knobSize,
              decoration: BoxDecoration(shape: BoxShape.circle, color: knob),
            ),
          ),
        ),
      ),
    );
  }
}
