import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: _CalculatorAppBar(),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSectionHeader(
                title: 'Calculator',
                subtitle: 'Responsive form layout ready for your calculation inputs.',
              ),
              SizedBox(height: AppSpacing.lg),
              AppSurfaceCard(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppFeatureTile(
                      icon: Icons.square_foot_rounded,
                      title: 'Catchment area',
                      subtitle: 'Configure roof surface size and runoff efficiency.',
                    ),
                    SizedBox(height: AppSpacing.md),
                    AppFeatureTile(
                      icon: Icons.cloud_outlined,
                      title: 'Rainfall volume',
                      subtitle: 'Enter average monthly or annual precipitation.',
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

class _CalculatorAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _CalculatorAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(title: const Text('Rainwater calculator'));
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
