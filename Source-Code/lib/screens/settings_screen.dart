import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../services/app_settings_store.dart';
import '../services/microphone_permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Comprehensive HearMore settings: Audio, Theme, Permissions, Privacy
/// (including clear location data), and App information.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onBack,
    this.settingsStore,
    this.permissionService = const PlatformMicrophonePermissionService(),
    this.onLargeTextChanged,
    this.onHighContrastChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback? onBack;
  final AppSettingsStore? settingsStore;
  final MicrophonePermissionService permissionService;
  final ValueChanged<bool>? onLargeTextChanged;
  final ValueChanged<bool>? onHighContrastChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AppSettingsStore _store;
  AppSettingsData _settings = const AppSettingsData();
  MicrophonePermissionStatus _micStatus = MicrophonePermissionStatus.denied;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store = widget.settingsStore ?? AppSettingsStore();
    unawaited(_loadAll());
  }

  Future<void> _loadAll() async {
    final loaded = await _store.load();
    final mic = await widget.permissionService.checkPermission();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _micStatus = mic;
      _loading = false;
    });
  }

  Future<void> _updateSettings(AppSettingsData next) async {
    setState(() => _settings = next);
    await _store.save(next);
  }

  Future<void> _refreshPermission() async {
    final mic = await widget.permissionService.checkPermission();
    if (!mounted) return;
    setState(() => _micStatus = mic);
  }

  Future<void> _clearLocationData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear location data?'),
        content: const Text(
          'This removes any cached location data stored locally by HearMore on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final updated = await _store.clearLocationData();
    if (!mounted) return;
    setState(() => _settings = updated);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Local location data cleared.')),
      );
  }

  Future<void> _resetDefaults() async {
    final reset = await _store.resetToDefaults();
    if (!mounted) return;
    setState(() => _settings = reset);
    widget.onThemeModeChanged(ThemeMode.system);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('App settings restored to safe defaults.')),
      );
  }

  String get _micStatusLabel => switch (_micStatus) {
        MicrophonePermissionStatus.granted => 'Allowed',
        MicrophonePermissionStatus.permanentlyDenied => 'Disabled in Settings',
        MicrophonePermissionStatus.denied => 'Not allowed',
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('Settings'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: ResponsiveContainer(
                maxWidth: 760,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppSectionHeader(
                      title: 'Audio',
                      subtitle: 'Safety limits and real-time processing preferences',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppSurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Safe volume ceiling', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Limits sudden loud peaks to protect your hearing.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.safeVolumeCeiling,
                            onChanged: (v) => _updateSettings(
                              _settings.copyWith(safeVolumeCeiling: v),
                            ),
                          ),
                          const Divider(height: AppSpacing.sm),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Feedback prevention', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Mutes output automatically if earphones disconnect.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.feedbackPrevention,
                            onChanged: (v) => _updateSettings(
                              _settings.copyWith(feedbackPrevention: v),
                            ),
                          ),
                          const Divider(height: AppSpacing.sm),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Low-latency audio path', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Uses compact buffers for responsive live speech monitoring.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.lowLatencyAudio,
                            onChanged: (v) => _updateSettings(
                              _settings.copyWith(lowLatencyAudio: v),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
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
                            selected: {widget.themeMode},
                            onSelectionChanged: (selection) =>
                                widget.onThemeModeChanged(selection.first),
                          ),
                          const Divider(height: AppSpacing.xl),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Large text', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Increases text size across all screens for easier reading.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.largeText,
                            onChanged: (v) {
                              _updateSettings(_settings.copyWith(largeText: v));
                              widget.onLargeTextChanged?.call(v);
                            },
                          ),
                          const Divider(height: AppSpacing.sm),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('High contrast', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Sharpens borders and contrast for screen readability.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.highContrast,
                            onChanged: (v) {
                              _updateSettings(_settings.copyWith(highContrast: v));
                              widget.onHighContrastChanged?.call(v);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeader(
                      title: 'Permissions',
                      subtitle: 'Manage device access used by HearMore',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppFeatureTile(
                      icon: _micStatus == MicrophonePermissionStatus.granted
                          ? Icons.mic_rounded
                          : Icons.mic_off_outlined,
                      title: 'Microphone permission',
                      subtitle: 'Status: $_micStatusLabel. Required only while Listening is active.',
                      trailing: TextButton(
                        onPressed: () async {
                          await widget.permissionService.openAppSettings();
                          await _refreshPermission();
                        },
                        child: const Text('Manage'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeader(
                      title: 'Privacy',
                      subtitle: 'Control local data, diagnostics, and location storage',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppSurfaceCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Share anonymous diagnostics', style: textTheme.titleMedium),
                            subtitle: Text(
                              'Off by default. Audio is never uploaded or recorded in the background.',
                              style: textTheme.bodySmall,
                            ),
                            value: _settings.shareDiagnostics,
                            onChanged: (v) => _updateSettings(
                              _settings.copyWith(shareDiagnostics: v),
                            ),
                          ),
                          const Divider(height: AppSpacing.lg),
                          Text('Location data', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _settings.locationDataClearedAt == null
                                ? 'No location history is actively tracked. Use this control to clear any cached location data.'
                                : 'Location data cleared (${_settings.storedLocationCount} cached entries).',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: _clearLocationData,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.error,
                              side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                            ),
                            icon: const Icon(Icons.location_off_outlined, size: 18),
                            label: const Text('Clear location data'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeader(
                      title: 'App',
                      subtitle: 'Version info and default configuration',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppFeatureTile(
                      icon: Icons.info_outline_rounded,
                      title: 'HearMore v1.0.0',
                      subtitle: 'Personal listening assistant. Not a clinically calibrated medical device.',
                      trailing: TextButton(
                        onPressed: _resetDefaults,
                        child: const Text('Reset'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
