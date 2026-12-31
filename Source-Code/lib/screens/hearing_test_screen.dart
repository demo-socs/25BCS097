import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

enum _ScreeningStatus { idle, running, paused, completed }

class _ScreeningStep {
  const _ScreeningStep({
    required this.ear,
    required this.frequencyHz,
  });

  final String ear;
  final int frequencyHz;

  String get frequencyLabel =>
      frequencyHz >= 1000 ? '${frequencyHz ~/ 1000} kHz' : '$frequencyHz Hz';
}

/// Preliminary hearing screening screen with instructions, live progress,
/// and Start / Pause / Resume / Stop controls.
class HearingTestScreen extends StatefulWidget {
  const HearingTestScreen({
    super.key,
    this.onBack,
  });

  final VoidCallback? onBack;

  @override
  State<HearingTestScreen> createState() => _HearingTestScreenState();
}

class _HearingTestScreenState extends State<HearingTestScreen> {
  static const List<_ScreeningStep> _steps = [
    _ScreeningStep(ear: 'Left ear', frequencyHz: 500),
    _ScreeningStep(ear: 'Left ear', frequencyHz: 1000),
    _ScreeningStep(ear: 'Left ear', frequencyHz: 2000),
    _ScreeningStep(ear: 'Left ear', frequencyHz: 4000),
    _ScreeningStep(ear: 'Right ear', frequencyHz: 500),
    _ScreeningStep(ear: 'Right ear', frequencyHz: 1000),
    _ScreeningStep(ear: 'Right ear', frequencyHz: 2000),
    _ScreeningStep(ear: 'Right ear', frequencyHz: 4000),
  ];

  Timer? _stepTimer;
  _ScreeningStatus _status = _ScreeningStatus.idle;
  int _currentStepIndex = 0;
  int _heardCount = 0;
  int _missedCount = 0;
  int _elapsedSeconds = 0;

  @override
  void dispose() {
    _stepTimer?.cancel();
    super.dispose();
  }

  double get _progress {
    if (_status == _ScreeningStatus.completed) return 1.0;
    if (_status == _ScreeningStatus.idle && _currentStepIndex == 0) return 0.0;
    return ((_currentStepIndex) / _steps.length).clamp(0.0, 1.0);
  }

  String get _statusLabel => switch (_status) {
        _ScreeningStatus.idle => 'Ready',
        _ScreeningStatus.running => 'In progress',
        _ScreeningStatus.paused => 'Paused',
        _ScreeningStatus.completed => 'Completed',
      };

  void _startTimer() {
    _stepTimer?.cancel();
    _stepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _status != _ScreeningStatus.running) return;
      setState(() => _elapsedSeconds++);
    });
  }

  void _startOrResume() {
    if (_status == _ScreeningStatus.idle || _status == _ScreeningStatus.completed) {
      setState(() {
        _currentStepIndex = 0;
        _heardCount = 0;
        _missedCount = 0;
        _elapsedSeconds = 0;
        _status = _ScreeningStatus.running;
      });
    } else if (_status == _ScreeningStatus.paused) {
      setState(() => _status = _ScreeningStatus.running);
    }
    _startTimer();
  }

  void _pause() {
    if (_status != _ScreeningStatus.running) return;
    _stepTimer?.cancel();
    setState(() => _status = _ScreeningStatus.paused);
  }

  void _stop() {
    _stepTimer?.cancel();
    setState(() {
      _status = _ScreeningStatus.idle;
      _currentStepIndex = 0;
      _heardCount = 0;
      _missedCount = 0;
      _elapsedSeconds = 0;
    });
  }

  void _recordResponse({required bool heard}) {
    if (_status != _ScreeningStatus.running) return;
    setState(() {
      if (heard) {
        _heardCount++;
      } else {
        _missedCount++;
      }

      if (_currentStepIndex + 1 >= _steps.length) {
        _stepTimer?.cancel();
        _status = _ScreeningStatus.completed;
      } else {
        _currentStepIndex++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final currentStep = _steps[_currentStepIndex];
    final percent = (_progress * 100).round();

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('Hearing Test'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AppSectionHeader(
                title: 'Preliminary Hearing Screening',
                subtitle: 'A quick guided check to help tune your comfort settings.',
              ),
              const SizedBox(height: AppSpacing.lg),
              AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Screening progress', style: textTheme.titleMedium),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: _status == _ScreeningStatus.completed
                                ? AppColors.success.withValues(alpha: 0.14)
                                : colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Text(
                            _statusLabel,
                            style: textTheme.labelMedium?.copyWith(
                              color: _status == _ScreeningStatus.completed
                                  ? AppColors.success
                                  : colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 10,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _status == _ScreeningStatus.completed
                              ? 'All ${_steps.length} steps completed'
                              : 'Step ${_currentStepIndex + 1} of ${_steps.length} · ${currentStep.ear} · ${currentStep.frequencyLabel}',
                          style: textTheme.bodySmall,
                        ),
                        Text(
                          '$percent% · ${_elapsedSeconds}s',
                          style: textTheme.labelMedium?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    if (_status == _ScreeningStatus.running) ...[
                      const SizedBox(height: AppSpacing.xl),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadii.md),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.hearing_rounded, size: 34, color: colors.primary),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Testing ${currentStep.ear} at ${currentStep.frequencyLabel}',
                              style: textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Tap below based on whether you notice the test prompt.',
                              style: textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => _recordResponse(heard: true),
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: const Text('I heard it'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _recordResponse(heard: false),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  label: const Text("Didn't hear"),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_status == _ScreeningStatus.completed) ...[
                      const SizedBox(height: AppSpacing.xl),
                      AppSurfaceCard(
                        backgroundColor: AppColors.success.withValues(alpha: 0.08),
                        borderColor: AppColors.success.withValues(alpha: 0.35),
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Preliminary summary', style: textTheme.titleMedium),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Heard $_heardCount of ${_steps.length} prompts '
                              '($_missedCount missed). Use this only as a comfort guide when tuning HearMore.',
                              style: textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        if (_status == _ScreeningStatus.idle ||
                            _status == _ScreeningStatus.completed)
                          FilledButton.icon(
                            onPressed: _startOrResume,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              _status == _ScreeningStatus.completed ? 'Restart' : 'Start',
                            ),
                          ),
                        if (_status == _ScreeningStatus.running)
                          FilledButton.tonalIcon(
                            onPressed: _pause,
                            icon: const Icon(Icons.pause_rounded),
                            label: const Text('Pause'),
                          ),
                        if (_status == _ScreeningStatus.paused)
                          FilledButton.icon(
                            onPressed: _startOrResume,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Resume'),
                          ),
                        if (_status == _ScreeningStatus.running ||
                            _status == _ScreeningStatus.paused)
                          OutlinedButton.icon(
                            onPressed: _stop,
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('Stop'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Instructions',
                subtitle: 'Prepare before starting the screening',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.volume_mute_outlined,
                title: '1. Find a quiet space',
                subtitle: 'Turn off TVs, fans, or other loud background sounds if possible.',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.headphones_rounded,
                title: '2. Wear earphones',
                subtitle: 'Wired or supported Bluetooth earphones help separate left and right ears.',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppFeatureTile(
                icon: Icons.tune_rounded,
                title: '3. Keep volume comfortable',
                subtitle: 'Start at a moderate volume and stop immediately if anything feels uncomfortable.',
              ),
              const SizedBox(height: AppSpacing.lg),
              const AppFeatureTile(
                icon: Icons.info_outline_rounded,
                title: 'Not a medical diagnosis',
                subtitle:
                    'HearMore screening is for personal comfort tuning only. Consult a qualified clinician for medical concerns.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
