import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class ListeningScreen extends StatefulWidget {
  const ListeningScreen({
    super.key,
    this.onBack,
    this.selectedMode = 'Conversation',
    this.onModeChanged,
  });

  final VoidCallback? onBack;
  final String selectedMode;
  final ValueChanged<String>? onModeChanged;

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  static const _modes = ['Conversation', 'Outdoor', 'Quiet', 'Focus'];

  bool _isListening = false;
  double _amplification = 0.45;
  double _noiseReduction = 0.55;
  late String _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.selectedMode;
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
                    ? 'Preview controls active. Adjust amplification and noise reduction below.'
                    : 'Tap Start Listening to activate your preferred sound profile.',
                actionLabel: _isListening ? 'Stop Listening' : 'Start Listening',
                actionIcon: _isListening ? Icons.stop_rounded : Icons.headset_mic_rounded,
                onAction: () => setState(() => _isListening = !_isListening),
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
