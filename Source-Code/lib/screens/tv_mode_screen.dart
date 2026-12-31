import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../models/tv_audio_profile.dart';
import '../services/audio_capture_service.dart';
import '../services/mode_settings_store.dart';
import '../services/speech_amplifier.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Dedicated TV Mode module with its own audio profile, 5-band equalizer,
/// persistent saved settings, and clear documentation of supported input sources.
class TvModeScreen extends StatefulWidget {
  const TvModeScreen({
    super.key,
    this.onBack,
    this.onProfileApplied,
    this.captureService = const PlatformAudioCaptureService(),
    this.modeSettingsStore,
  });

  final VoidCallback? onBack;
  final ValueChanged<TvAudioProfile>? onProfileApplied;
  final AudioCaptureService captureService;
  final ModeSettingsStore? modeSettingsStore;

  @override
  State<TvModeScreen> createState() => _TvModeScreenState();
}

class _TvModeScreenState extends State<TvModeScreen> {
  late final ModeSettingsStore _store;
  TvAudioProfile _profile = TvAudioProfiles.dialogue;

  @override
  void initState() {
    super.initState();
    _store = widget.modeSettingsStore ?? ModeSettingsStore();
    unawaited(_restoreSaved());
  }

  Future<void> _restoreSaved() async {
    final saved = await _store.load('tv');
    final matched = TvAudioProfiles.all.firstWhere(
      (p) => p.presetName == saved.presetName,
      orElse: () => TvAudioProfiles.dialogue,
    );
    var restored = matched.copyWith(
      amplification: saved.amplification,
      noiseReduction: saved.noiseReduction,
      limiterEnabled: saved.limiterEnabled,
      speechFocus: saved.speechFocus,
    );
    if (restored.bands.length >= 4) {
      restored = restored
          .withBandGain(0, saved.bassDb)
          .withBandGain(2, saved.midDb)
          .withBandGain(3, saved.trebleDb);
    }
    if (!mounted) return;
    setState(() => _profile = restored);
    unawaited(saved.applyToEngine(widget.captureService));
  }

  void _selectPreset(TvAudioProfile preset) {
    setState(() => _profile = preset);
  }

  void _updateBand(int index, double gainDb) {
    setState(() => _profile = _profile.withBandGain(index, gainDb));
  }

  void _resetPreset() {
    setState(() => _profile = TvAudioProfiles.dialogue);
  }

  void _applyProfile() {
    final settings = ModeEngineSettings.fromTvProfile(_profile);
    unawaited(_store.save(settings));
    unawaited(settings.applyToEngine(widget.captureService));
    widget.onProfileApplied?.call(_profile);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('TV ${_profile.presetName} profile saved and applied to audio engine.'),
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
        title: const Text('TV Mode'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 780,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppHeroBanner(
                eyebrow: 'TV Audio Profile · ${_profile.presetName}',
                title: 'Clearer TV dialogue',
                subtitle:
                    '${_profile.description} (+${gainDb.toStringAsFixed(1)} dB boost · ${(_profile.noiseReduction * 100).round()}% noise filter)',
                actionLabel: 'Apply TV Profile',
                actionIcon: Icons.tv_rounded,
                onAction: _applyProfile,
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppSectionHeader(
                title: 'Audio Profile Presets',
                subtitle: 'Choose a preset tailored for television audio',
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
                  for (final preset in TvAudioProfiles.all)
                    ChoiceChip(
                      label: Text(preset.presetName),
                      selected: _profile.presetName == preset.presetName,
                      onSelected: (_) => _selectPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: '5-Band Equalizer',
                subtitle: 'Adjust frequency balance from -6 dB to +6 dB',
              ),
              const SizedBox(height: AppSpacing.md),
              AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    for (var i = 0; i < _profile.bands.length; i++) ...[
                      _EqBandRow(
                        band: _profile.bands[i],
                        onChanged: (value) => _updateBand(i, value),
                      ),
                      if (i < _profile.bands.length - 1)
                        const Divider(height: AppSpacing.lg),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Supported Audio Input Sources',
                subtitle: 'What works directly with your phone and what requires an adapter',
              ),
              const SizedBox(height: AppSpacing.md),
              for (final source in TvAudioProfiles.supportedInputSources) ...[
                AppFeatureTile(
                  icon: source.supported
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  title: source.title,
                  subtitle: source.description,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm + 2,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: source.supported
                          ? AppColors.success.withValues(alpha: 0.14)
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      source.statusLabel,
                      style: textTheme.labelMedium?.copyWith(
                        color: source.supported ? AppColors.success : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EqBandRow extends StatelessWidget {
  const _EqBandRow({
    required this.band,
    required this.onChanged,
  });

  final TvEqBand band;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final formatted = band.gainDb >= 0
        ? '+${band.gainDb.toStringAsFixed(1)} dB'
        : '${band.gainDb.toStringAsFixed(1)} dB';

    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(band.frequencyLabel, style: textTheme.titleSmall?.copyWith(color: colors.onSurface)),
              Text(band.roleLabel, style: textTheme.bodySmall),
            ],
          ),
        ),
        Expanded(
          child: Slider(
            value: band.gainDb,
            min: -6.0,
            max: 6.0,
            divisions: 24,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 64,
          child: Text(
            formatted,
            textAlign: TextAlign.end,
            style: textTheme.labelMedium?.copyWith(color: colors.primary),
          ),
        ),
      ],
    );
  }
}
