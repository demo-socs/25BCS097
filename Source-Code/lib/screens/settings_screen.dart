import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onBack,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: onBack,
              ),
        title: const Text('Settings'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppSectionHeader(
                title: 'Appearance',
                subtitle: 'Choose your preferred light or dark theme',
              ),
              const SizedBox(height: AppSpacing.md),
              AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Theme mode', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.md),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_outlined),
                          label: Text('System'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined),
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined),
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (selection) => onThemeModeChanged(selection.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Audio & Safety',
                subtitle: 'Manage protection and listening preferences',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.volume_down_rounded,
                title: 'Safe volume ceiling',
                subtitle: 'Automatically limits sudden loud peaks to protect your hearing.',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.accessibility_new_rounded,
                title: 'Readable display',
                subtitle: 'High-contrast blue-and-white typography scaled for clarity.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
