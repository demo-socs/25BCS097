import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class HearingTestScreen extends StatelessWidget {
  const HearingTestScreen({
    super.key,
    this.onBack,
  });

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: onBack,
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
                title: 'Hearing Screening',
                subtitle: 'A quick guided check to help personalize amplification levels.',
              ),
              const SizedBox(height: AppSpacing.lg),
              AppEmptyState(
                icon: Icons.hearing_rounded,
                title: 'Find a quiet space',
                message:
                    'Use headphones and keep volume comfortable before starting your screening check.',
                actionLabel: 'Begin Screening',
                onAction: () {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Interactive tone screening flow ready to connect.'),
                      ),
                    );
                },
              ),
              const SizedBox(height: AppSpacing.xl),
              const AppFeatureTile(
                icon: Icons.info_outline_rounded,
                title: 'Not a medical diagnosis',
                subtitle:
                    'HearMore screening is for personal comfort tuning only. Consult a clinician for medical concerns.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
