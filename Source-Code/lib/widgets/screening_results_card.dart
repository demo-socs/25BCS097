import 'package:material_ui/material_ui.dart';

import '../services/test_tone_service.dart';
import '../theme/app_theme.dart';
import 'app_components.dart';

/// Displays a simple, non-diagnostic summary of preliminary screening responses
/// along with a per-prompt response log and a retake action.
class ScreeningResultsCard extends StatelessWidget {
  const ScreeningResultsCard({
    super.key,
    required this.summary,
    required this.onRetake,
  });

  final ScreeningSessionSummary summary;
  final VoidCallback onRetake;

  String get _plainObservation {
    if (summary.totalPrompts == 0) {
      return 'No responses were recorded yet.';
    }
    final ratio = summary.heardCount / summary.totalPrompts;
    if (ratio >= 0.85) {
      return 'Most test tones were heard at the selected safe level.';
    }
    if (ratio >= 0.5) {
      return 'Some tones were missed. You can retake the check in a quieter room or adjust the safe tone level.';
    }
    return 'Many tones were missed. Please check earphone fit and retake in a quiet space, or speak with a hearing professional.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSurfaceCard(
          backgroundColor: colors.surface,
          borderColor: colors.primary.withValues(alpha: 0.35),
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Results Summary', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(_plainObservation, style: textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.lg),
              AppResponsiveGrid(
                maxColumns: 2,
                children: [
                  AppStatCard(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Prompts Heard',
                    value: '${summary.heardCount} / ${summary.totalPrompts}',
                    caption: '${summary.missedCount} missed',
                  ),
                  AppStatCard(
                    icon: Icons.timer_outlined,
                    label: 'Avg Response',
                    value: '${summary.averageResponseTimeMs} ms',
                    caption: 'Across all prompts',
                  ),
                  AppStatCard(
                    icon: Icons.hearing_rounded,
                    label: 'Left Ear',
                    value: '${summary.leftEarHeard} / 4',
                    caption: '500 Hz – 4 kHz',
                  ),
                  AppStatCard(
                    icon: Icons.hearing_rounded,
                    label: 'Right Ear',
                    value: '${summary.rightEarHeard} / 4',
                    caption: '500 Hz – 4 kHz',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Results are not a diagnosis',
                            style: textTheme.titleSmall?.copyWith(color: colors.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(summary.disclaimer, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('Screening Responses', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < summary.responses.length; i++) ...[
                _ResponseRow(response: summary.responses[i]),
                if (i < summary.responses.length - 1) const Divider(height: AppSpacing.md),
              ],
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: onRetake,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Retake screening'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResponseRow extends StatelessWidget {
  const _ResponseRow({required this.response});

  final ScreeningResponse response;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final statusColor = response.heard ? AppColors.success : colors.error;

    return Row(
      children: [
        Icon(
          response.heard ? Icons.check_circle_rounded : Icons.cancel_rounded,
          size: 18,
          color: statusColor,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${response.ear} · ${response.frequencyLabel}',
                style: textTheme.titleSmall?.copyWith(color: colors.onSurface),
              ),
              Text(
                'Level ${(response.level * 100).round()}% · ${response.responseTimeMs} ms',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            response.heard ? 'Heard' : 'Missed',
            style: textTheme.labelMedium?.copyWith(color: statusColor),
          ),
        ),
      ],
    );
  }
}
