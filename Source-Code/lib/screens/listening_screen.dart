import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../models/listening_mode.dart';
import '../models/tone_settings.dart';
import '../services/audio_capture_service.dart';
import '../services/local_history_store.dart';
import '../services/microphone_permission_service.dart';
import '../services/mode_settings_store.dart';
import '../services/speech_amplifier.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class ListeningScreen extends StatefulWidget {
  const ListeningScreen({
    super.key,
    this.onBack,
    this.selectedMode = 'Conversation',
    this.onModeChanged,
    this.permissionService = const PlatformMicrophonePermissionService(),
    this.captureService = const PlatformAudioCaptureService(),
    this.toneStore,
    this.modeSettingsStore,
    this.historyStore,
  });

  final VoidCallback? onBack;
  final String selectedMode;
  final ValueChanged<String>? onModeChanged;
  final MicrophonePermissionService permissionService;
  final AudioCaptureService captureService;
  final ToneSettingsStore? toneStore;
  final ModeSettingsStore? modeSettingsStore;
  final LocalHistoryStore? historyStore;

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> with WidgetsBindingObserver {
  StreamSubscription<AudioCaptureEvent>? _captureSubscription;
  AudioCaptureState _captureState = AudioCaptureState.idle;
  AudioOutputRoute _outputRoute = const AudioOutputRoute.unknown();
  bool _requestingPermission = false;
  MicrophonePermissionStatus? _lastPermissionStatus;
  String? _captureError;
  String? _focusNotice;
  double _inputLevel = 0.0;
  bool _limiterActive = false;
  bool _noiseSuppressionActive = false;
  double _amplification = ListeningModes.conversation.amplification;
  double _noiseReduction = ListeningModes.conversation.noiseReduction;
  bool _limiterEnabled = ListeningModes.conversation.limiterEnabled;
  bool _speechFocus = ListeningModes.conversation.speechFocus;
  late final ToneSettingsStore _toneStore;
  late final ModeSettingsStore _modeStore;
  DateTime? _sessionStartedAt;
  ToneSettings _tone = TonePresets.balanced;
  late String _mode;

  bool get _isListening => _captureState == AudioCaptureState.running;

  @override
  void initState() {
    super.initState();
    _toneStore = widget.toneStore ?? ToneSettingsStore();
    _modeStore = widget.modeSettingsStore ?? ModeSettingsStore();
    final initialPreset = ListeningModes.byName(widget.selectedMode);
    _mode = initialPreset.name;
    _amplification = initialPreset.amplification;
    _noiseReduction = initialPreset.noiseReduction;
    _limiterEnabled = initialPreset.limiterEnabled;
    _speechFocus = initialPreset.speechFocus;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadSavedTone());
    unawaited(_restoreModeIfSupported(_mode));
    _captureSubscription = widget.captureService.events.listen(
      _handleCaptureEvent,
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _captureState = AudioCaptureState.error;
          _inputLevel = 0.0;
          _captureError = 'Microphone stream interrupted unexpectedly.';
        });
      },
    );
    // Never request microphone permission or start listening automatically.
  }

  @override
  void didUpdateWidget(covariant ListeningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedMode != widget.selectedMode) {
      _mode = widget.selectedMode;
      unawaited(_restoreModeIfSupported(_mode));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isListening) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_stopCapture(nextState: AudioCaptureState.paused));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _captureSubscription?.cancel();
    if (_isListening) {
      unawaited(widget.captureService.stop());
    }
    super.dispose();
  }

  void _handleCaptureEvent(AudioCaptureEvent event) {
    if (!mounted) return;
    setState(() {
      if (event.level != null) {
        _inputLevel = event.level!;
      }
      if (event.limiterActive != null) {
        _limiterActive = event.limiterActive!;
      }
      if (event.noiseSuppressionActive != null) {
        _noiseSuppressionActive = event.noiseSuppressionActive!;
      }
      if (event.state != null) {
        _captureState = event.state!;
        if (_captureState != AudioCaptureState.running) {
          _inputLevel = 0.0;
          _limiterActive = false;
          _noiseSuppressionActive = false;
        }
      }
      if (event.route != null) {
        _outputRoute = event.route!;
      }
      if (event.focusStatus != null) {
        _focusNotice = switch (event.focusStatus) {
          'lost' => 'Listening paused because another app took audio focus.',
          'lostTransient' => 'Listening paused temporarily for another audio alert.',
          'duck' => 'Another app requested temporary audio ducking.',
          'feedbackGuard' =>
            'Earphones disconnected. Playback muted to prevent acoustic feedback.',
          'gained' => null,
          _ => _focusNotice,
        };
      }
      if (event.errorMessage != null) {
        _captureError = event.errorMessage;
      }
    });
  }

  Future<void> _restoreModeIfSupported(String modeName) async {
    final key = modeName.toLowerCase();
    if (key != 'conversation' && key != 'tv' && key != 'crowd') return;
    final saved = await _modeStore.restoreAndApply(key, widget.captureService);
    if (!mounted) return;
    setState(() {
      _amplification = saved.amplification;
      _noiseReduction = saved.effectiveNoiseReduction;
      _limiterEnabled = saved.limiterEnabled;
      _speechFocus = saved.speechFocus;
      if (saved.bassDb != 0.0 || saved.midDb != 0.0 || saved.trebleDb != 0.0) {
        _tone = _tone.copyWith(
          presetName: saved.presetName,
          bassDb: saved.bassDb,
          midDb: saved.midDb,
          trebleDb: saved.trebleDb,
        );
      }
    });
  }

  void _selectMode(ListeningModePreset preset) {
    setState(() {
      _mode = preset.name;
      _amplification = preset.amplification;
      _noiseReduction = preset.noiseReduction;
      _limiterEnabled = preset.limiterEnabled;
      _speechFocus = preset.speechFocus;
    });
    _pushProcessingParams();
    unawaited(_restoreModeIfSupported(preset.name));
    widget.onModeChanged?.call(preset.name);
  }

  Future<void> _toggleListening() async {
    if (_requestingPermission || _captureState == AudioCaptureState.starting) return;

    if (_isListening) {
      await _stopCapture(nextState: AudioCaptureState.idle);
      return;
    }

    final shouldRequest = await _showPermissionRationaleDialog();
    if (shouldRequest != true || !mounted) return;

    setState(() {
      _requestingPermission = true;
      _captureError = null;
      _focusNotice = null;
    });

    final status = await widget.permissionService.requestPermission();
    if (!mounted) return;

    setState(() {
      _requestingPermission = false;
      _lastPermissionStatus = status;
    });

    if (status != MicrophonePermissionStatus.granted) {
      setState(() => _captureState = AudioCaptureState.idle);
      return;
    }

    setState(() => _captureState = AudioCaptureState.starting);
    final result = await widget.captureService.start();
    if (!mounted) return;

    if (result.success) {
      final route = await widget.captureService.getOutputRoute();
      await widget.captureService.updateProcessingParams(
        amplification: _amplification,
        noiseReduction: _noiseReduction,
        limiterEnabled: _limiterEnabled,
        speechFocus: _speechFocus,
        mode: _mode,
        bassDb: _tone.bassDb,
        midDb: _tone.midDb,
        trebleDb: _tone.trebleDb,
      );
      if (!mounted) return;
      setState(() {
        _outputRoute = route;
        _captureState = AudioCaptureState.running;
        _captureError = null;
        _sessionStartedAt = DateTime.now();
      });
    } else {
      setState(() {
        _captureState = AudioCaptureState.error;
        _inputLevel = 0.0;
        _captureError = result.errorMessage ?? 'Unable to start microphone capture.';
      });
    }
  }

  Future<void> _stopCapture({required AudioCaptureState nextState}) async {
    final startedAt = _sessionStartedAt;
    _sessionStartedAt = null;
    if (startedAt != null && widget.historyStore != null) {
      final durationSec = DateTime.now().difference(startedAt).inSeconds.clamp(0, 86400);
      unawaited(
        widget.historyStore!.addSession(
          ListeningSessionRecord(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            mode: _mode,
            durationSeconds: durationSec,
            amplification: _amplification,
            noiseReduction: _noiseReduction,
            timestamp: DateTime.now(),
          ),
        ),
      );
    }
    await widget.captureService.stop();
    if (!mounted) return;
    setState(() {
      _captureState = nextState;
      _inputLevel = 0.0;
    });
  }

  Future<bool?> _showPermissionRationaleDialog() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.mic_none_rounded, size: 32),
        title: const Text('Microphone access needed'),
        content: const Text(
          'HearMore uses your microphone only while you turn Listening on to amplify speech '
          'and reduce background noise in real time. Audio is never recorded without your action.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadSavedTone() async {
    final saved = await _toneStore.load();
    if (!mounted) return;
    setState(() => _tone = saved);
  }

  void _selectTonePreset(ToneSettings preset) {
    setState(() => _tone = preset);
    _pushProcessingParams();
  }

  Future<void> _saveToneSettings() async {
    await _toneStore.save(_tone);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Saved tone preset: ${_tone.presetName}.')),
      );
  }

  void _pushProcessingParams() {
    unawaited(
      widget.captureService.updateProcessingParams(
        amplification: _amplification,
        noiseReduction: _noiseReduction,
        limiterEnabled: _limiterEnabled,
        speechFocus: _speechFocus,
        mode: _mode,
        bassDb: _tone.bassDb,
        midDb: _tone.midDb,
        trebleDb: _tone.trebleDb,
      ),
    );
    final key = _mode.toLowerCase();
    if (key == 'conversation') {
      unawaited(
        _modeStore.save(
          ModeEngineSettings(
            modeKey: 'conversation',
            presetName: _mode,
            amplification: _amplification,
            noiseReduction: _noiseReduction,
            limiterEnabled: _limiterEnabled,
            speechFocus: _speechFocus,
            bassDb: _tone.bassDb,
            midDb: _tone.midDb,
            trebleDb: _tone.trebleDb,
          ),
        ),
      );
    }
  }

  void _resetToSafeDefaults() {
    setState(() {
      _amplification = SpeechAmplifierDefaults.defaultGainLevel;
      _noiseReduction = SpeechAmplifierDefaults.defaultNoiseReduction;
      _limiterEnabled = true;
      _speechFocus = _mode == ListeningModes.conversation.name;
    });
    _pushProcessingParams();
  }

  Widget _buildOutputRouteCard(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final connected = _outputRoute.connected;
    final icon = switch (_outputRoute.routeType) {
      'bluetooth' => Icons.bluetooth_audio_rounded,
      'wired' => Icons.headphones_rounded,
      _ => Icons.volume_off_rounded,
    };

    return AppSurfaceCard(
      backgroundColor:
          connected ? colors.surface : colors.surfaceContainerHighest,
      borderColor:
          connected ? colors.outlineVariant : AppColors.warning.withValues(alpha: 0.55),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: connected ? colors.primary : AppColors.warning,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_outputRoute.label, style: textTheme.titleSmall?.copyWith(color: colors.onSurface)),
                const SizedBox(height: 2),
                Text(
                  connected
                      ? 'Processed audio is routed safely to your earphones.'
                      : 'Playback is muted to prevent feedback. Connect wired or Bluetooth earphones to hear processed audio.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionBanner(BuildContext context) {
    final status = _lastPermissionStatus;
    if (status == null || status == MicrophonePermissionStatus.granted) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isPermanent = status == MicrophonePermissionStatus.permanentlyDenied;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppSurfaceCard(
        backgroundColor: colors.errorContainer.withValues(alpha: 0.45),
        borderColor: colors.error.withValues(alpha: 0.4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mic_off_rounded, color: colors.error, size: 22),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    isPermanent
                        ? 'Microphone access is disabled'
                        : 'Microphone permission denied',
                    style: textTheme.titleMedium?.copyWith(color: colors.onSurface),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              isPermanent
                  ? 'Listening cannot start without microphone access. Open app Settings and '
                      'allow Microphone for HearMore, then try again.'
                  : 'Listening stays off until you allow microphone access. Tap Try again whenever '
                      'you are ready.',
              style: textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (isPermanent)
                  FilledButton.icon(
                    onPressed: widget.permissionService.openAppSettings,
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Open Settings'),
                  ),
                OutlinedButton(
                  onPressed: _toggleListening,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusNoticeBanner(BuildContext context) {
    final message = _captureError ?? _focusNotice;
    if (message == null) return const SizedBox.shrink();

    final isError = _captureError != null;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppSurfaceCard(
        backgroundColor: isError
            ? colors.errorContainer.withValues(alpha: 0.4)
            : colors.surfaceContainerHighest,
        borderColor: isError ? colors.error.withValues(alpha: 0.4) : colors.outlineVariant,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
              color: isError ? colors.error : colors.primary,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(message, style: textTheme.bodyMedium?.copyWith(color: colors.onSurface)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final String eyebrow = switch (_captureState) {
      AudioCaptureState.running => 'Active · $_mode',
      AudioCaptureState.starting => 'Starting · $_mode',
      AudioCaptureState.paused => 'Paused · $_mode',
      AudioCaptureState.error => 'Stopped · $_mode',
      AudioCaptureState.idle => 'Standby · $_mode',
    };

    final String actionLabel = _requestingPermission
        ? 'Requesting…'
        : (_captureState == AudioCaptureState.starting
            ? 'Starting…'
            : (_isListening ? 'Stop Listening' : 'Start Listening'));

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('Listening'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppHeroBanner(
                eyebrow: eyebrow,
                title: _isListening
                    ? 'Audio assist is on'
                    : (_captureState == AudioCaptureState.paused
                        ? 'Listening paused'
                        : 'Ready to listen'),
                subtitle: _isListening
                    ? 'Low-latency microphone capture active. Adjust amplification and noise reduction below.'
                    : 'Tap Start Listening to review microphone access and activate your preferred sound profile.',
                actionLabel: actionLabel,
                actionIcon: _isListening ? Icons.stop_rounded : Icons.headset_mic_rounded,
                onAction: _toggleListening,
              ),
              if (_isListening) ...[
                const SizedBox(height: AppSpacing.md),
                AppSurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Live input level', style: textTheme.labelMedium),
                          Wrap(
                            spacing: AppSpacing.xs,
                            children: [
                              if (_noiseSuppressionActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(AppRadii.pill),
                                  ),
                                  child: Text(
                                    'Noise filter on',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (_limiterActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warning.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(AppRadii.pill),
                                  ),
                                  child: Text(
                                    'Limiter engaged',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.warning,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: LinearProgressIndicator(
                          value: _inputLevel,
                          minHeight: 8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _buildOutputRouteCard(context),
              _buildPermissionBanner(context),
              _buildStatusNoticeBanner(context),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 16, color: colors.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'No background recording. Microphone capture pauses on app switch or audio focus loss.',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Listening Modes',
                subtitle: 'Choose a preset tuned for your surroundings',
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in ListeningModes.all)
                    ChoiceChip(
                      label: Text(preset.name),
                      selected: _mode == preset.name,
                      onSelected: (_) => _selectMode(preset),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppFeatureTile(
                icon: _speechFocus ? Icons.record_voice_over_rounded : Icons.tune_rounded,
                title: '$_mode mode',
                subtitle: ListeningModes.byName(_mode).description,
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppSectionHeader(
                title: 'Sound Controls',
                subtitle: 'Adjustable speech gain with clipping protection',
                trailing: TextButton(
                  onPressed: _resetToSafeDefaults,
                  child: const Text('Safe defaults'),
                ),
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
                          '+${SpeechAmplifierDefaults.gainDbFromSlider(_amplification).toStringAsFixed(1)} dB',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _amplification,
                      onChanged: (v) {
                        setState(() => _amplification = v);
                        _pushProcessingParams();
                      },
                    ),
                    const Divider(height: AppSpacing.xxl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Noise Suppression', style: textTheme.titleMedium),
                            Text(
                              'Low latency · Preserves speech clarity',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                        Text(
                          '${(_noiseReduction * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _noiseReduction,
                      onChanged: (v) {
                        setState(() => _noiseReduction = v);
                        _pushProcessingParams();
                      },
                    ),
                    const Divider(height: AppSpacing.xxl),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Clipping protection', style: textTheme.titleMedium),
                      subtitle: Text(
                        _limiterEnabled
                            ? 'Soft limiter prevents distortion above -0.5 dBFS'
                            : 'Soft limiter off (hard ceiling still enforced)',
                        style: textTheme.bodySmall,
                      ),
                      value: _limiterEnabled,
                      onChanged: (enabled) {
                        setState(() => _limiterEnabled = enabled);
                        _pushProcessingParams();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppSectionHeader(
                title: 'Tone & Equalizer',
                subtitle: 'Active preset: ${_tone.presetName}',
                trailing: TextButton.icon(
                  onPressed: _saveToneSettings,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in TonePresets.all)
                    ChoiceChip(
                      label: Text(preset.presetName),
                      selected: _tone.presetName == preset.presetName,
                      onSelected: (_) => _selectTonePreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    _ToneSliderRow(
                      label: 'Bass',
                      frequency: '120 Hz',
                      valueDb: _tone.bassDb,
                      onChanged: (v) {
                        setState(() => _tone = _tone.copyWith(presetName: 'Custom', bassDb: v));
                        _pushProcessingParams();
                      },
                    ),
                    const Divider(height: AppSpacing.lg),
                    _ToneSliderRow(
                      label: 'Midrange',
                      frequency: '1 kHz',
                      valueDb: _tone.midDb,
                      onChanged: (v) {
                        setState(() => _tone = _tone.copyWith(presetName: 'Custom', midDb: v));
                        _pushProcessingParams();
                      },
                    ),
                    const Divider(height: AppSpacing.lg),
                    _ToneSliderRow(
                      label: 'Treble',
                      frequency: '4 kHz',
                      valueDb: _tone.trebleDb,
                      onChanged: (v) {
                        setState(() => _tone = _tone.copyWith(presetName: 'Custom', trebleDb: v));
                        _pushProcessingParams();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToneSliderRow extends StatelessWidget {
  const _ToneSliderRow({
    required this.label,
    required this.frequency,
    required this.valueDb,
    required this.onChanged,
  });

  final String label;
  final String frequency;
  final double valueDb;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final formatted = valueDb >= 0
        ? '+${valueDb.toStringAsFixed(1)} dB'
        : '${valueDb.toStringAsFixed(1)} dB';

    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.titleSmall?.copyWith(color: colors.onSurface)),
              Text(frequency, style: textTheme.bodySmall),
            ],
          ),
        ),
        Expanded(
          child: Slider(
            value: valueDb,
            min: ToneSettings.minDb,
            max: ToneSettings.maxDb,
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
