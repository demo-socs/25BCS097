import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../services/microphone_permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class ListeningScreen extends StatefulWidget {
  const ListeningScreen({
    super.key,
    this.onBack,
    this.selectedMode = 'Conversation',
    this.onModeChanged,
    this.permissionService = const PlatformMicrophonePermissionService(),
  });

  final VoidCallback? onBack;
  final String selectedMode;
  final ValueChanged<String>? onModeChanged;
  final MicrophonePermissionService permissionService;

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  static const _modes = ['Conversation', 'Outdoor', 'Quiet', 'Focus'];

  bool _isListening = false;
  bool _requestingPermission = false;
  MicrophonePermissionStatus? _lastPermissionStatus;
  double _amplification = 0.45;
  double _noiseReduction = 0.55;
  late String _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.selectedMode;
    // Never request microphone permission or start listening automatically.
  }

  @override
  void didUpdateWidget(covariant ListeningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedMode != widget.selectedMode) {
      _mode = widget.selectedMode;
    }
  }

  void _selectMode(String mode) {
    setState(() => _mode = mode);
    widget.onModeChanged?.call(mode);
  }

  Future<void> _toggleListening() async {
    if (_requestingPermission) return;

    if (_isListening) {
      setState(() => _isListening = false);
      return;
    }

    final shouldRequest = await _showPermissionRationaleDialog();
    if (shouldRequest != true || !mounted) return;

    setState(() => _requestingPermission = true);
    final status = await widget.permissionService.requestPermission();
    if (!mounted) return;

    setState(() {
      _requestingPermission = false;
      _lastPermissionStatus = status;
      _isListening = status == MicrophonePermissionStatus.granted;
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
        title: const Text('Listening'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppHeroBanner(
                eyebrow: _isListening ? 'Active · $_mode' : 'Standby · $_mode',
                title: _isListening ? 'Audio assist is on' : 'Ready to listen',
                subtitle: _isListening
                    ? 'Microphone active only while Listening is turned on. Adjust amplification and noise reduction below.'
                    : 'Tap Start Listening to review microphone access and activate your preferred sound profile.',
                actionLabel: _requestingPermission
                    ? 'Requesting…'
                    : (_isListening ? 'Stop Listening' : 'Start Listening'),
                actionIcon: _isListening ? Icons.stop_rounded : Icons.headset_mic_rounded,
                onAction: _toggleListening,
              ),
              _buildPermissionBanner(context),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 16, color: colors.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'No background recording. Microphone access starts only after your action and permission.',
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
                  for (final mode in _modes)
                    ChoiceChip(
                      label: Text(mode),
                      selected: _mode == mode,
                      onSelected: (_) => _selectMode(mode),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Sound Controls',
                subtitle: 'Fine-tune comfort and clarity',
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
                        Text('Amplification', style: textTheme.titleMedium),
                        Text(
                          '${(_amplification * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _amplification,
                      onChanged: (v) => setState(() => _amplification = v),
                    ),
                    const Divider(height: AppSpacing.xxl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Noise Reduction', style: textTheme.titleMedium),
                        Text(
                          '${(_noiseReduction * 100).round()}%',
                          style: textTheme.titleSmall?.copyWith(color: colors.primary),
                        ),
                      ],
                    ),
                    Slider(
                      value: _noiseReduction,
                      onChanged: (v) => setState(() => _noiseReduction = v),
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
