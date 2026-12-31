import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../models/crowd_mode_profile.dart';
import '../services/audio_capture_service.dart';
import '../services/mode_settings_store.dart';
import '../services/speech_amplifier.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Dedicated Crowd Mode module tuned for busy, noisy environments,
/// with persistent saved settings connected to the audio engine.
class CrowdModeScreen extends StatefulWidget {
  const CrowdModeScreen({
    super.key,
    this.onBack,
    this.onProfileApplied,
    this.captureService = const PlatformAudioCaptureService(),
    this.modeSettingsStore,
  });

  final VoidCallback? onBack;
  final ValueChanged<CrowdModeProfile>? onProfileApplied;
  final AudioCaptureService captureService;
  final ModeSettingsStore? modeSettingsStore;

  @override
  State<CrowdModeScreen> createState() => _CrowdModeScreenState();
}

class _CrowdModeScreenState extends State<CrowdModeScreen> {
  late final ModeSettingsStore _store;
  CrowdModeProfile _profile = CrowdModeProfiles.cafe;

  @override
  void initState() {
    super.initState();
    _store = widget.modeSettingsStore ?? ModeSettingsStore();
    unawaited(_restoreSaved());
  }

  Future<void> _restoreSaved() async {
    final saved = await _store.load('crowd');
    final matched = CrowdModeProfiles.all.firstWhere(
      (p) => p.presetName == saved.presetName,
      orElse: () => CrowdModeProfiles.cafe,
    );
    final restored = matched.copyWith(
      amplification: saved.amplification,
      noiseReduction: saved.noiseReduction,
      ambientAttenuation: saved.ambientAttenuation,
      limiterEnabled: saved.limiterEnabled,
      speechFocus: saved.speechFocus,
      windGuard: saved.windGuard,
    );
    if (!mounted) return;
    setState(() => _profile = restored);
    unawaited(saved.applyToEngine(widget.captureService));
  }

  void _selectPreset(CrowdModeProfile preset) {
    setState(() => _profile = preset);
  }

  void _resetPreset() {
    setState(() => _profile = CrowdModeProfiles.cafe);
  }

  void _applyProfile() {
    final settings = ModeEngineSettings.fromCrowdProfile(_profile);
    unawaited(_store.save(settings));
    unawaited(settings.applyToEngine(widget.captureService));
    widget.onProfileApplied?.call(_profile);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Crowd ${_profile.presetName} profile saved and applied to audio engine.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gainDb = SpeechAmplifierDefaults.gainDbFromSlider(_profile.amplification);

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('Crowd Mode'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 780,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppHeroBanner(
                eyebrow: 'Busy Environment · ${_profile.presetName}',
                title: 'Focus through the crowd',
                subtitle:
                    '${_profile.description} (+${gainDb.toStringAsFixed(1)} dB boost · ${(_profile.noiseReduction * 100).round()}% noise suppression)',
                actionLabel: 'Apply Crowd Profile',
                actionIcon: Icons.groups_rounded,
                onAction: _applyProfile,
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppSectionHeader(
                title: 'Environment Presets',
                subtitle: 'Select the setting closest to your surroundings',
                trailing: TextButton(
                  onPressed: _resetPreset,
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in CrowdModeProfiles.all)
                    ChoiceChip(
                      label: Text(preset.presetName),
                      selected: _profile.presetName == preset.presetName,
                      onSelected: (_) => _selectPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Speech-Focused Settings',
                subtitle: 'Balance voice clarity against background chatter',
              ),
              const SizedBox(height: AppSpacing.md),
              AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Speech amplification', style: textTheme.titleMedium),
                        Text(
                          '+${gainDb.toStringAsFixed(1)} dB',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _profile.amplification,
                      onChanged: (v) =>
                          setState(() => _profile = _profile.copyWith(amplification: v)),
                    ),
                    const Divider(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Crowd noise suppression', style: textTheme.titleMedium),
                        Text(
                          '${(_profile.noiseReduction * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _profile.noiseReduction,
                      onChanged: (v) =>
                          setState(() => _profile = _profile.copyWith(noiseReduction: v)),
                    ),
                    const Divider(height: AppSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Ambient attenuation', style: textTheme.titleMedium),
                        Text(
                          '${(_profile.ambientAttenuation * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _profile.ambientAttenuation,
                      onChanged: (v) =>
                          setState(() => _profile = _profile.copyWith(ambientAttenuation: v)),
                    ),
                    const Divider(height: AppSpacing.xl),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Speech focus', style: textTheme.titleMedium),
                      subtitle: Text(
                        'Emphasizes nearby vocal clarity over steady background noise.',
                        style: textTheme.bodySmall,
                      ),
                      value: _profile.speechFocus,
                      onChanged: (v) =>
                          setState(() => _profile = _profile.copyWith(speechFocus: v)),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Wind & rumble guard', style: textTheme.titleMedium),
                      subtitle: Text(
                        'Helpful outdoors, near fans, or in moving vehicles.',
                        style: textTheme.bodySmall,
                      ),
                      value: _profile.windGuard,
                      onChanged: (v) => setState(() => _profile = _profile.copyWith(windGuard: v)),
                    ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Safe peak limiter', style: textTheme.titleMedium),
                      subtitle: Text(
                        'Protects your ears from sudden loud dishes, horns, or applause.',
                        style: textTheme.bodySmall,
                      ),
                      value: _profile.limiterEnabled,
                      onChanged: (v) =>
                          setState(() => _profile = _profile.copyWith(limiterEnabled: v)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Busy Environment Tips',
                subtitle: 'Get the clearest possible speech pickup',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.headphones_rounded,
                title: 'Use snug earphones',
                subtitle: 'Better passive seal helps lower background volume before processing.',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.smartphone_rounded,
                title: 'Point the mic toward the speaker',
                subtitle: 'Angle the bottom of your phone toward the person you are talking with.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
