import 'package:material_ui/material_ui.dart';

import 'portrait_layout.dart';

/// Still a stub: landscape currently reuses the portrait layout.
class LandscapeLayout extends StatelessWidget {
  const LandscapeLayout({super.key, this.isDarkMode, this.onToggleTheme});

  final bool? isDarkMode;
  final VoidCallback? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    return PortraitLayout(
      isDarkMode: isDarkMode,
      onToggleTheme: onToggleTheme,
    );
  }
}
