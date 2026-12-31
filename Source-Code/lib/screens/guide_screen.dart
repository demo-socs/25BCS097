import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Water guide')),
      body: const SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: 'Harvesting tips',
                subtitle: 'Practical guidance structured with reusable cards.',
              ),
              SizedBox(height: AppSpacing.lg),
              AppResponsiveGrid(
                maxColumns: 2,
                children: [
                  AppFeatureTile(
                    icon: Icons.cleaning_services_outlined,
                    title: 'First-flush diverters',
                    subtitle: 'Redirect initial runoff to keep dust and debris out of storage.',
                  ),
                  AppFeatureTile(
                    icon: Icons.filter_alt_outlined,
                    title: 'Gutter screening',
                    subtitle: 'Use fine mesh guards to reduce leaves and sediment buildup.',
                  ),
                  AppFeatureTile(
                    icon: Icons.shield_outlined,
                    title: 'Covered tanks',
                    subtitle: 'Keep storage sealed from sunlight and insects to maintain water quality.',
                  ),
                  AppFeatureTile(
                    icon: Icons.build_outlined,
                    title: 'Seasonal checks',
                    subtitle: 'Inspect gutters, pipes, and overflows before peak rainfall months.',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
